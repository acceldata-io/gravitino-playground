\c db;

CREATE SCHEMA IF NOT EXISTS movies;

CREATE TABLE IF NOT EXISTS movies.genres (
  genre_id SERIAL PRIMARY KEY,
  name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS movies.movies (
  movie_id SERIAL PRIMARY KEY,
  title VARCHAR(200) NOT NULL UNIQUE,
  release_year INT CHECK (release_year >= 1888),
  duration_minutes INT CHECK (duration_minutes > 0),
  language VARCHAR(50),
  imdb_rating NUMERIC(3,1) CHECK (imdb_rating BETWEEN 0 AND 10),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS movies.actors (
  actor_id SERIAL PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL UNIQUE,
  birth_date DATE,
  country VARCHAR(80)
);

CREATE TABLE IF NOT EXISTS movies.movie_genres (
  movie_id INT NOT NULL REFERENCES movies.movies(movie_id) ON DELETE CASCADE,
  genre_id INT NOT NULL REFERENCES movies.genres(genre_id) ON DELETE CASCADE,
  PRIMARY KEY (movie_id, genre_id)
);

CREATE TABLE IF NOT EXISTS movies.movie_cast (
  movie_id INT NOT NULL REFERENCES movies.movies(movie_id) ON DELETE CASCADE,
  actor_id INT NOT NULL REFERENCES movies.actors(actor_id) ON DELETE CASCADE,
  character_name VARCHAR(120),
  billing_order INT CHECK (billing_order > 0),
  PRIMARY KEY (movie_id, actor_id)
);

CREATE TABLE IF NOT EXISTS movies.reviews (
  review_id SERIAL PRIMARY KEY,
  movie_id INT NOT NULL REFERENCES movies.movies(movie_id) ON DELETE CASCADE,
  reviewer_name VARCHAR(100) NOT NULL,
  rating INT NOT NULL CHECK (rating BETWEEN 1 AND 10),
  review_text TEXT,
  reviewed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO movies.genres (name) VALUES
  ('Action'),
  ('Sci-Fi'),
  ('Drama'),
  ('Thriller'),
  ('Comedy')
ON CONFLICT (name) DO NOTHING;

INSERT INTO movies.movies (title, release_year, duration_minutes, language, imdb_rating) VALUES
  ('Inception', 2010, 148, 'English', 8.8),
  ('Interstellar', 2014, 169, 'English', 8.7),
  ('Parasite', 2019, 132, 'Korean', 8.5),
  ('The Dark Knight', 2008, 152, 'English', 9.0),
  ('3 Idiots', 2009, 170, 'Hindi', 8.4)
ON CONFLICT (title) DO NOTHING;

INSERT INTO movies.actors (full_name, birth_date, country) VALUES
  ('Leonardo DiCaprio', '1974-11-11', 'USA'),
  ('Matthew McConaughey', '1969-11-04', 'USA'),
  ('Song Kang-ho', '1967-01-17', 'South Korea'),
  ('Christian Bale', '1974-01-30', 'UK'),
  ('Aamir Khan', '1965-03-14', 'India')
ON CONFLICT (full_name) DO NOTHING;

INSERT INTO movies.movie_genres (movie_id, genre_id)
SELECT m.movie_id, g.genre_id
FROM movies.movies m
JOIN movies.genres g ON
  (m.title = 'Inception' AND g.name IN ('Action', 'Sci-Fi', 'Thriller')) OR
  (m.title = 'Interstellar' AND g.name IN ('Drama', 'Sci-Fi')) OR
  (m.title = 'Parasite' AND g.name IN ('Drama', 'Thriller')) OR
  (m.title = 'The Dark Knight' AND g.name IN ('Action', 'Drama', 'Thriller')) OR
  (m.title = '3 Idiots' AND g.name IN ('Comedy', 'Drama'))
ON CONFLICT DO NOTHING;

INSERT INTO movies.movie_cast (movie_id, actor_id, character_name, billing_order)
SELECT
  m.movie_id,
  a.actor_id,
  CASE
    WHEN m.title = 'Inception' THEN 'Cobb'
    WHEN m.title = 'Interstellar' THEN 'Cooper'
    WHEN m.title = 'Parasite' THEN 'Kim Ki-taek'
    WHEN m.title = 'The Dark Knight' THEN 'Bruce Wayne'
    WHEN m.title = '3 Idiots' THEN 'Rancho'
  END,
  1
FROM movies.movies m
JOIN movies.actors a ON
  (m.title = 'Inception' AND a.full_name = 'Leonardo DiCaprio') OR
  (m.title = 'Interstellar' AND a.full_name = 'Matthew McConaughey') OR
  (m.title = 'Parasite' AND a.full_name = 'Song Kang-ho') OR
  (m.title = 'The Dark Knight' AND a.full_name = 'Christian Bale') OR
  (m.title = '3 Idiots' AND a.full_name = 'Aamir Khan')
ON CONFLICT DO NOTHING;

INSERT INTO movies.reviews (movie_id, reviewer_name, rating, review_text)
SELECT movie_id, 'Critic A', 9, 'Excellent storytelling and performances.'
FROM movies.movies
WHERE title = 'Inception'
ON CONFLICT DO NOTHING;

INSERT INTO movies.reviews (movie_id, reviewer_name, rating, review_text)
SELECT movie_id, 'Critic B', 10, 'Mind-bending and emotional sci-fi masterpiece.'
FROM movies.movies
WHERE title = 'Interstellar'
ON CONFLICT DO NOTHING;

INSERT INTO movies.reviews (movie_id, reviewer_name, rating, review_text)
SELECT movie_id, 'Critic C', 9, 'Sharp social commentary with suspense.'
FROM movies.movies
WHERE title = 'Parasite'
ON CONFLICT DO NOTHING;

INSERT INTO movies.reviews (movie_id, reviewer_name, rating, review_text)
SELECT movie_id, 'Critic D', 10, 'One of the best superhero films ever made.'
FROM movies.movies
WHERE title = 'The Dark Knight'
ON CONFLICT DO NOTHING;

INSERT INTO movies.reviews (movie_id, reviewer_name, rating, review_text)
SELECT movie_id, 'Critic E', 8, 'Entertaining and thoughtful drama-comedy.'
FROM movies.movies
WHERE title = '3 Idiots'
ON CONFLICT DO NOTHING;
