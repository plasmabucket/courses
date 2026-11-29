-- Task 16
USE MyDatabase;

/* Recreate tables, but this time with primary keys. */
CREATE TABLE Region (
    RegionID int IDENTITY(1,1) PRIMARY KEY,
    RegionDescription nchar(50) UNIQUE NOT NULL
    );

CREATE TABLE Territories (
    TerritoryID int PRIMARY KEY,
    TerritoryDescription nchar(50) NOT NULL,
    RegionID int NOT NULL
);

/* SSMS automatically created clustered indexes for primary keys */

CREATE INDEX idxTerritoryDescription ON Territories (TerritoryDescription);
