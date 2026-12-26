-- Task 13, ex. 3*
WITH Squad_Stats AS (
    SELECT
        ms.squad_id,
        ms.name AS squad_name,
        ms.formation_type,
        d.name AS leader_name
    FROM
        Military_Squads ms
    LEFT JOIN
        Dwarves d ON d.dwarf_id = ms.leader_id
),
Battle_Stats AS (
    SELECT
        sb.squad_id,
        COUNT(sb.report_id) AS total_battles,
        COUNT(CASE WHEN sb.outcome = 'Victory' THEN sb.report_id END) AS victories,
        SUM(sb.casualties) AS total_casualties,
        SUM(sb.enemy_casualties) AS total_enemy_casualties
    FROM
        Squad_Battles sb
    GROUP BY
        sb.squad_id
),
Membership_Stats AS (
    SELECT
        sm.squad_id,
        COUNT(CASE WHEN sm.exit_date IS NULL THEN sm.dwarf_id END) AS current_members,
        COUNT(DISTINCT sm.dwarf_id) AS total_members_ever
    FROM
        Squad_Members sm
    GROUP BY
        sm.squad_id
),
Equipment_Stats AS (
    SELECT
        se.squad_id,
        SUM(e.quality * se.quantity)::DECIMAL /
            NULLIF(SUM(se.quantity), 0) AS avg_equipment_quality
    FROM
        Squad_Equipment se
    LEFT JOIN
        Equipment e ON e.equipment_id = se.equipment_id
    GROUP BY
        se.squad_id
),
Training_Stats AS (
    SELECT
        st.squad_id,
        SUM(ns.num_sessions) AS total_training_sessions,
        SUM(st.effectiveness * ns.num_sessions)::DECIMAL /
            NULLIF(SUM(ns.num_sessions), 0) AS avg_training_effectiveness
    FROM
        Squad_Training st
    JOIN (
            -- Assumes frequency is num of sessions per week
            SELECT st2.schedule_id,
                FLOOR(EXTRACT(DAY FROM (t.current_time - st2.date))::DECIMAL /
                    7 * st2.frequency) AS num_sessions
            FROM Squad_Training st2
            CROSS JOIN (
                    SELECT MAX(sb.date) AS current_time
                    FROM Squad_Battles sb
                ) t
            WHERE st2.date < t.current_time
        ) ns ON ns.schedule_id = st.schedule_id
    GROUP BY
        st.squad_id
),
Combat_Skill_Improvement AS (
    SELECT
        si.squad_id,
        AVG(si.combat_skill_improvement) AS avg_combat_skill_improvement
    FROM (
        SELECT sb.squad_id, sb.report_id,
            COUNT(s.skill_id) AS combat_skill_improvement
        FROM Squad_Battles sb
        LEFT JOIN Squad_Members sm ON sm.squad_id = sb.squad_id
            AND sm.join_date < sb.date
            AND (COALESCE(sm.exit_date > sb.date, FALSE) OR sm.exit_date IS NULL)
        LEFT JOIN Dwarf_Skills ds ON ds.dwarf_id = sm.dwarf_id
            AND ds.date = sb.date
        LEFT JOIN Skills s ON s.skill_id = ds.skill_id
            AND s.skill_type = 'Combat'
        GROUP BY sb.squad_id, sb.report_id
    ) si
    GROUP BY
        si.squad_id
),
Training_Battle_Correlation AS (
    SELECT
        sb.squad_id,
        CORR(CASE WHEN sb.outcome = 'Victory' THEN 1 ELSE 0 END,
            COALESCE((
                SELECT SUM(FLOOR(EXTRACT(DAY FROM (sb.date - st.date))::DECIMAL /
                    7 * st.frequency) * st.effectiveness) AS num_effective_sessions
                FROM Squad_Training st
                WHERE st.squad_id = sb.squad_id
                    AND st.date < sb.date
                GROUP BY st.squad_id
            ), 0)
        ) AS training_battle_correlation
    FROM
        Squad_Battles sb
    GROUP BY
        sb.squad_id
)
SELECT
    ss.squad_id,
    ss.squad_name,
    ss.formation_type,
    ss.leader_name,

    -- Battle metrics
    COALESCE(bs.total_battles, 0) AS total_battles,
    COALESCE(bs.victories, 0) AS victories,
    ROUND(bs.victories::DECIMAL /
        NULLIF(bs.total_battles, 0) * 100, 2) AS victory_percentage,
    ROUND(bs.total_casualties::DECIMAL /
        NULLIF(bs.total_battles, 0), 2) AS casualty_rate,
    ROUND(bs.total_enemy_casualties::DECIMAL /
        NULLIF(bs.total_casualties, 0), 2) AS casualty_exchange_ratio,

    -- Membership metrics
    ms.current_members,
    ms.total_members_ever,
    ROUND(ms.current_members::DECIMAL /
        NULLIF(ms.total_members_ever, 0) * 100, 2) AS retention_rate,

    -- Equipment metrics
    COALESCE(ROUND(es.avg_equipment_quality, 2), 0) AS avg_equipment_quality,

    -- Training metrics
    COALESCE(ts.total_training_sessions, 0) AS total_training_sessions,
    ROUND(ts.avg_training_effectiveness, 2) AS avg_training_effectiveness,
    --training_battle_correlation

    -- Skill metrics
    ROUND(csi.avg_combat_skill_improvement, 2) AS avg_combat_skill_improvement,

    -- Correlation between training and battle victories
    ROUND(tbc.training_battle_correlation, 2) AS training_battle_correlation,

    -- Overall score
    ROUND(
        COALESCE((bs.victories::DECIMAL / NULLIF(bs.total_battles, 0)), 0) * 0.20
        + COALESCE(csi.avg_combat_skill_improvement, 0) / 5 * 0.15
        + COALESCE(es.avg_equipment_quality, 0) / 5 * 0.15
        + COALESCE(ts.total_training_sessions * ts.avg_training_effectiveness , 0) / 200 * 0.15
        + COALESCE(tbc.training_battle_correlation, 0) * 0.15
        + COALESCE(1 - (bs.total_casualties::DECIMAL / NULLIF(bs.total_battles, 0)) / 50, 0) * 0.20,
        3
    ) AS overall_effectiveness_score,

    --Related entities for REST API
    JSON_OBJECT(
        'member_ids', (
            SELECT JSON_ARRAYAGG(sm.dwarf_id)
            FROM Squad_Members sm
            WHERE sm.squad_id = ss.squad_id
                AND sm.exit_date IS NULL
        ),
        'equipment_ids', (
            SELECT JSON_ARRAYAGG(DISTINCT se.equipment_id)
            FROM Squad_Equipment se
            WHERE se.squad_id = ss.squad_id
        ),
        'battle_report_ids', (
            SELECT JSON_ARRAYAGG(sb.report_id)
            FROM Squad_Battles sb
            WHERE sb.squad_id = ss.squad_id
        ),
        'training_ids', (
            SELECT JSON_ARRAYAGG(st.schedule_id)
            FROM Squad_Training st
            WHERE st.squad_id = ss.squad_id
        )
    ) AS related_entities
FROM
    Squad_Stats ss
LEFT JOIN
    Battle_Stats bs ON bs.squad_id = ss.squad_id
LEFT JOIN
    Membership_Stats ms ON ms.squad_id = ss.squad_id
LEFT JOIN
    Equipment_Stats es ON es.squad_id = ss.squad_id
LEFT JOIN
    Training_Stats ts ON ts.squad_id = ss.squad_id
LEFT JOIN
    Combat_Skill_Improvement csi ON csi.squad_id = ss.squad_id
LEFT JOIN
    Training_Battle_Correlation tbc ON tbc.squad_id = ss.squad_id
ORDER BY
    overall_effectiveness_score DESC;
