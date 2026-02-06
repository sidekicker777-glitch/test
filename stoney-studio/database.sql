CREATE TABLE IF NOT EXISTS `stoney_labels` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `owner` varchar(50) NOT NULL,
  `name` varchar(100) NOT NULL,
  `icon` varchar(255) DEFAULT NULL,
  `artists` longtext DEFAULT '[]',
  PRIMARY KEY (`id`),
  UNIQUE KEY `owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `stoney_artists` (
  `owner` varchar(50) NOT NULL,
  `artist_name` varchar(64) NOT NULL,
  `tier` varchar(32) DEFAULT NULL,
  `total_sales` int(11) NOT NULL DEFAULT 0,
  `last_milestone` int(11) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `stoney_song_sales` (
  `owner` varchar(50) NOT NULL,
  `title` varchar(128) NOT NULL,
  `sales` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`owner`, `title`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `stoney_songs` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `owner` varchar(50) NOT NULL,
  `title` varchar(128) NOT NULL,
  `link` varchar(255) DEFAULT NULL,
  `artwork` varchar(255) DEFAULT NULL,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `owner_title` (`owner`, `title`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;