-- Task 6, ex. 2
SELECT
    d.dwarf_id,
    d.name,
    d.age,
    d.profession,
    JSON_OBJECT(
        KEY 'skill_ids' VALUE (
            SELECT JSON_ARRAYAGG(ds.skill_id)
            FROM Dwarf_Skills ds
            WHERE d.dwarf_id = ds.dwarf_id
        ),
        KEY 'assignment_ids' VALUE (
            SELECT JSON_ARRAYAGG(da.assignment_id)
            FROM Dwarf_Assignments da
            WHERE d.dwarf_id = da.dwarf_id
                AND da.end_date IS NULL
        ),
        KEY 'squad_ids' VALUE (
            SELECT JSON_ARRAYAGG(sm.squad_id)
            FROM Squad_Members sm
            WHERE d.dwarf_id = sm.dwarf_id
        ),
        KEY 'equipment_ids' VALUE (
            SELECT JSON_ARRAYAGG(de.equipment_id)
            FROM Dwarf_Equipment de
            WHERE d.dwarf_id = de.dwarf_id
        )
    ) AS related_entities
FROM
    Dwarves d;


-- Task 6, ex. 3
SELECT
    w.workshop_id,
    w.name,
    w.type,
    w.quality,
    JSON_OBJECT(
        KEY 'craftsdwarf_ids' VALUE (
            SELECT JSON_ARRAYAGG(wc.dwarf_id)
            FROM Workshop_Craftsdwarves wc
            WHERE w.workshop_id = wc.workshop_id
        ),
        KEY 'project_ids' VALUE (
            SELECT JSON_ARRAYAGG(p.project_id)
            FROM Projects p
            WHERE w.workshop_id = p.workshop_id
                AND p.status = 'in_progress'
        ),
        KEY 'input_material_ids' VALUE (
            SELECT JSON_ARRAYAGG(wm.material_id)
            FROM Workshop_Materials wm
            WHERE w.workshop_id = wm.workshop_id
                AND wm.is_input
        ),
        KEY 'output_product_ids' VALUE (
            SELECT JSON_ARRAYAGG(wp.product_id)
            FROM Workshop_Products wp
            WHERE w.workshop_id = wp.workshop_id
        )
    ) AS related_entities
FROM
    Workshops w;


-- Task 6, ex. 4
SELECT
    ms.squad_id,
    ms.name,
    ms.formation_type,
    ms.leader_id,
    JSON_OBJECT(
        KEY 'member_ids' VALUE (
            SELECT JSON_ARRAYAGG(sm.dwarf_id)
            FROM Squad_Members sm
            WHERE ms.squad_id = sm.squad_id
                AND sm.exit_date IS NULL
        ),
        KEY 'equipment_ids' VALUE (
            SELECT JSON_ARRAYAGG(se.equipment_id)
            FROM Squad_Equipment se
            WHERE ms.squad_id = se.squad_id
        ),
        KEY 'operation_ids' VALUE (
            SELECT JSON_ARRAYAGG(so.operation_id)
            FROM Squad_Operations so
            WHERE ms.squad_id = so.squad_id
        ),
        KEY 'training_schedule_ids' VALUE (
            SELECT JSON_ARRAYAGG(st.schedule_id)
            FROM Squad_Training st
            WHERE ms.squad_id = st.squad_id
        ),
        KEY 'battle_report_ids' VALUE (
            SELECT JSON_ARRAYAGG(sb.report_id)
            FROM Squad_Battles sb
            WHERE ms.squad_id = sb.squad_id
        )
    ) AS related_entities
FROM
    Military_Squads ms;
