# /tmp/read_fileset.py
import json
import os
from pyspark.sql import SparkSession
from gravitino.api.credential.s3_secret_key_credential import S3SecretKeyCredential
from gravitino.api.credential.s3_token_credential import S3TokenCredential

GRAVITINO_URI = os.getenv("GRAVITINO_URI", "http://gravitino:8090")
METALAKE = os.getenv("GRAVITINO_METALAKE", "demo")
CATALOG = os.getenv("GRAVITINO_CATALOG", "s3_fileset")
SCHEMA = os.getenv("GRAVITINO_SCHEMA", "test_catalog")
FILESET = os.getenv("GRAVITINO_FILESET", "test_fileset")
TARGET_FILE = os.getenv("TARGET_FILE", "2025.csv")
GRAVITINO_USER = os.getenv("GRAVITINO_USER", "anonymous")
os.environ.setdefault("GRAVITINO_USER", GRAVITINO_USER)
os.environ.setdefault("HADOOP_USER_NAME", GRAVITINO_USER)
os.environ.setdefault("SPARK_USER", GRAVITINO_USER)

def ensure_gravitino_client():
    try:
        from gravitino import GravitinoClient, NameIdentifier
        return GravitinoClient, NameIdentifier
    except ImportError as exc:
        raise RuntimeError(
            "Missing python client. Install inside the container: "
            "pip install apache-gravitino==1.0.0"
        ) from exc


def get_attr_value(obj, names):
    for name in names:
        if hasattr(obj, name):
            value = getattr(obj, name)
            return value() if callable(value) else value
    return None


def load_fileset():
    GravitinoClient, NameIdentifier = ensure_gravitino_client()
    client = GravitinoClient(uri=GRAVITINO_URI, metalake_name=METALAKE)
    catalog = client.load_catalog(name=CATALOG)
    ident = NameIdentifier.of(SCHEMA, FILESET)
    fileset = catalog.as_fileset_catalog().load_fileset(ident=ident)
    fileset_payload = get_attr_value(fileset, ["to_dict", "as_dict", "dict"])
    if fileset_payload is None:
        fileset_payload = {"repr": str(fileset)}
    print("Gravitino fileset:", json.dumps(fileset_payload, indent=2, default=str))
    return fileset

def apply_fileset_props(spark, props):
    # Apply any Hadoop / S3 configs stored in the fileset metadata
    hconf = spark._jsc.hadoopConfiguration()
    s3_key_map = {
        "s3-access-key": "fs.s3a.access.key",
        "s3-secret-key": "fs.s3a.secret.key",
        "s3-session-token": "fs.s3a.session.token",
        "s3-endpoint": "fs.s3a.endpoint",
        "s3-region": "fs.s3a.endpoint.region",
        "s3-path-style-access": "fs.s3a.path.style.access",
    }
    for k, v in props.items():
        if k.startswith("spark.hadoop."):
            spark.conf.set(k, v)
        elif k.startswith("fs.s3") or k.startswith("fs.s3a"):
            hconf.set(k, v)
        elif k in s3_key_map:
            hconf.set(s3_key_map[k], v)


def apply_fileset_credentials(spark, fileset):
    if not hasattr(fileset, "support_credentials"):
        return
    support = fileset.support_credentials()
    if not support:
        return
    creds = support.get_credentials()
    if not creds:
        return
    print("Gravitino credentials:", json.dumps(creds, indent=2, default=str))

    hconf = spark._jsc.hadoopConfiguration()
    print("================================================")
    for cred in creds:
        print("Gravitino credential:", json.dumps(cred, indent=2, default=str))
        if isinstance(cred, S3SecretKeyCredential):
            print("Gravitino credentials: S3SecretKeyCredential")
            print("Gravitino credential access_key_id:", cred.access_key_id())
            print("Gravitino credential secret_access_key:", cred.secret_access_key())
            spark.conf.set("spark.hadoop.fs.s3a.access.key", cred.access_key_id())
            spark.conf.set("spark.hadoop.fs.s3a.secret.key", cred.secret_access_key())
            hconf.set("fs.s3a.access.key", cred.access_key_id())
            hconf.set("fs.s3a.secret.key", cred.secret_access_key())
        elif isinstance(cred, S3TokenCredential):
            print("Gravitino credentials: S3TokenCredential")
            print("Gravitino credential access_key_id:", cred.access_key_id())
            print("Gravitino credential secret_access_key:", cred.secret_access_key())
            print("Gravitino credential session_token:", cred.session_token())
            spark.conf.set("spark.hadoop.fs.s3a.access.key", cred.access_key_id())
            spark.conf.set("spark.hadoop.fs.s3a.secret.key", cred.secret_access_key())
            spark.conf.set("spark.hadoop.fs.s3a.session.token", cred.session_token())
            hconf.set("fs.s3a.access.key", cred.access_key_id())
            hconf.set("fs.s3a.secret.key", cred.secret_access_key())
            hconf.set("fs.s3a.session.token", cred.session_token())

if __name__ == "__main__":
    spark = SparkSession.builder.appName("ReadFilesetViaGravitino").getOrCreate()

    fileset = load_fileset()
    storage = get_attr_value(fileset, ["storage_location", "storageLocation"])
    if not storage:
        raise RuntimeError(f"No storageLocation in fileset: {fileset}")

    # Configure S3/Hadoop from fileset properties if present
    props = get_attr_value(fileset, ["properties", "get_properties"]) or {}
    print("Gravitino fileset properties:", json.dumps(props, indent=2, sort_keys=True))
    apply_fileset_props(spark, props)
    apply_fileset_credentials(spark, fileset)

    all_conf = spark.sparkContext.getConf().getAll()

    # Print each configuration in a loop
    print("==============SPARK___CONFIGURATIONS==================================")
    for item in sorted(all_conf, key=lambda p: p[0]):
        print(f"{item[0]}: {item[1]}")
    print("==============SPARK___CONFIGURATIONS==================================")

    # Build full path to the file inside the fileset
    if storage.endswith(TARGET_FILE):
        path = storage
    else:
        path = storage.rstrip("/") + "/" + TARGET_FILE

    print(f"Reading from: {path}")
    df = spark.read.option("header", "true").csv(path)
    df.show(20, truncate=False)

    spark.stop()