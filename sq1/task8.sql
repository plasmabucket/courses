-- Task 8, ex. 1*
-- PostgreSQL syntax
SELECT
    e.expedition_id,
    e.destination,
    e.status,
    ROUND(
        100.0 * (
            SELECT COUNT(em.dwarf_id)
            FROM Expedition_Members em
            WHERE e.expedition_id = em.expedition_id
                AND em.survived
        ) / (
            SELECT COUNT(em.dwarf_id)
            FROM Expedition_Members em
            WHERE e.expedition_id = em.expedition_id
        ), 2
    ) AS survival_rate,
    (
        SELECT SUM(ea.value)
        FROM Expedition_Artifacts ea
        WHERE e.expedition_id = ea.expedition_id
    ) AS artifacts_value,
    (
        SELECT COUNT(es.site_id)
        FROM Expedition_Sites es
        WHERE e.expedition_id = es.expedition_id
            AND es.discovery_date = (
                SELECT MIN(es2.discovery_date)
                FROM Expedition_Sites es2
                WHERE es.site_id = es2.site_id
            )
    ) AS discovered_sites,
    ROUND(
        100.0 * (
            SELECT COUNT(ec.creature_id)
            FROM Expedition_Creatures ec
            WHERE e.expedition_id = ec.expedition_id
                AND ec.outcome = 'success'  -- Which outcome counts as successful is unknown.
        ) / (
            SELECT COUNT(ec.creature_id)
            FROM Expedition_Creatures ec
            WHERE e.expedition_id = ec.expedition_id
        ), 2
    ) AS encounter_success_rate,
    (
        SELECT COUNT(ds.skill_id)
        FROM Dwarf_Skills ds
        WHERE ds.dwarf_id IN (
                SELECT em.dwarf_id
                FROM Expedition_Members em
                WHERE e.expedition_id = em.expedition_id
            )
            AND ds.date BETWEEN e.departure_date AND e.return_date
    ) AS skill_improvement,
    (e.return_date - e.departure_date) AS expedition_duration,
    ROUND(
        -- Success score formula is unknown.
        -- For now it uses weighted sum with survival rate as overall multiplier.
        survival_rate / 100.0 * (
            artifacts_value / 100000.0 * 0.25
            + discovered_sites / 10.0 * 0.25
            + encounter_success_rate / 100.0 * 0.25
            + skill_improvement / 50.0 * 0.25
        ), 2
    ) AS overall_success_score,
    JSON_BUILD_OBJECT(
        'member_ids', (
            SELECT JSON_AGG(em.dwarf_id)
            FROM Expedition_Members em
            WHERE e.expedition_id = em.expedition_id
        ),
        'artifact_ids', (
            SELECT JSON_AGG(ea.artifact_id)
            FROM Expedition_Artifacts ea
            WHERE e.expedition_id = ea.expedition_id
        ),
        'site_ids', (
            SELECT JSON_AGG(es.site_id)
            FROM Expedition_Sites es
            WHERE e.expedition_id = es.expedition_id
                AND es.discovery_date = (
                    SELECT MIN(es2.discovery_date)
                    FROM Expedition_Sites es2
                    WHERE es.site_id = es2.site_id
                )
        )
    ) AS related_entities
FROM
    Expeditions e;
