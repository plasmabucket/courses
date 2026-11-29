-- Task 18, ex. 1
SELECT *
FROM Dwarves JOIN Squads
ON Dwarves.squad_id = Squads.squad_id;


-- Task 18, ex. 2
SELECT * FROM Dwarves
WHERE profession = 'miner' AND squad_id IS NULL;


-- Task 18, ex. 3
SELECT * FROM Tasks
WHERE priority = (SELECT MAX(priority) FROM Tasks)
    AND status = 'pending';


-- Task 18, ex. 4
SELECT owner_id, COUNT(item_id) AS NumItemsOwned
FROM Items
WHERE owner_id IS NOT NULL
GROUP BY owner_id;


-- Task 18, ex. 5
SELECT Squads.squad_id, COUNT(Dwarves.dwarf_id) AS SquadSize
FROM Squads LEFT JOIN Dwarves
ON Squads.squad_id = Dwarves.squad_id
GROUP BY Squads.squad_id;


-- Task 18, ex. 6
SELECT Dwarves.profession, COUNT(Tasks.task_id) AS TaskCount
FROM Dwarves JOIN Tasks
ON Dwarves.dwarf_id = Tasks.assigned_to
WHERE Tasks.status = 'pending' OR Tasks.status = 'in_progress'
GROUP BY Dwarves.profession
HAVING TaskCount = (
    SELECT MAX(TaskCount2) FROM (
        SELECT COUNT(t2.task_id) AS TaskCount2
        FROM Dwarves d2 JOIN Tasks t2
        ON d2.dwarf_id = t2.assigned_to
        WHERE t2.status = 'pending' OR t2.status = 'in_progress'
        GROUP BY d2.profession
        )
    );


-- Task 18, ex. 7
SELECT Items.type, AVG(Dwarves.age) AS AvgOwnerAge
FROM Items JOIN Dwarves
ON Items.owner_id = Dwarves.dwarf_id
GROUP BY Items.type;


-- Task 18, ex. 8
SELECT Dwarf.dwarf_id, Dwarf.age, Items.item_id AS OwnedItem
FROM Dwarf LEFT JOIN Items
ON Dwarf.dwarf_id = Items.owner_id
WHERE Items.owner_id IS NULL
    AND Dwarf.age > (SELECT AVG(age) FROM Dwarves);
