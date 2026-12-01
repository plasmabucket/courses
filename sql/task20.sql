-- Task 20, ex. 1
SELECT
    S.squad_id,
    S.name AS SquadName
FROM
    Squads S
WHERE
    S.leader_id NOT IN (SELECT D.dwarf_id FROM Dwarves D);


-- Task 20, ex. 2
SELECT
    name,
    age
FROM
    Dwarves
WHERE
    age > 150
    AND profession = 'Warrior';


-- Task 20, ex. 3
SELECT
    D.name,
    D.age
FROM
    Dwarves D
WHERE
    D.dwarf_id IN (SELECT I.owner_id FROM Items I WHERE I.type = 'weapon');


-- Task 20, ex. 4
SELECT
    D.name,
    T.status AS TaskStatus,
    COUNT(T.task_id) AS TaskCount
FROM
    Dwarves D
LEFT JOIN
    Tasks T
ON
    D.dwarf_id = T.assigned_to
GROUP BY
    D.dwarf_id, D.name, T.status;


-- Task 20, ex. 5
SELECT
    T.task_id,
    T.description AS TaskDescription
FROM
    Tasks T
WHERE
    T.assigned_to IN (
    SELECT
        D.dwarf_id
    FROM
        Dwarves D
    WHERE
        D.squad_id IN (
        SELECT
            S.squad_id
        FROM
            Squads
        WHERE
            S.name = 'Guardians'
        )
    );


-- Task 20, ex. 6
SELECT
    D1.name AS DwarfName,
    D2.name AS RelatedTo,
    R.relationship AS Relationship
FROM
    Dwarves D1
LEFT JOIN
    Relationships R
ON
    D1.dwarf_id = R.dwarf_id
    AND R.relationship IN ('Родитель', 'Брат', 'Сестра', 'Сын', 'Дочь')
LEFT JOIN
    Dwarves D2
ON
    R.related_to = D2.dwarf_id;
