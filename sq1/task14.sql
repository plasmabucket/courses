-- Task 14, ex. 4*
WITH Caravan_Trade_Stats AS (
    SELECT
        c.caravan_id,
        c.civilization_type,
        COALESCE(SUM(tt.value), 0) AS caravan_trade_value,
        COALESCE(SUM(
            -- Assumes balance_direction is 'Export' or 'Import'
            CASE WHEN tt.balance_direction = 'Export' THEN tt.value
                WHEN tt.balance_direction = 'Import' THEN -tt.value
            END
        ), 0) AS caravan_trade_balance
    FROM
        Caravans c
    LEFT JOIN
        Trade_Transactions tt ON tt.caravan_id = c.caravan_id
    GROUP BY
        c.caravan_id, c.civilization_type
),
Caravan_Diplomacy_Stats AS (
    SELECT
        de.caravan_id,
        SUM(de.relationship_change) AS caravan_relationship_change
    FROM
        Diplomatic_Events de
    GROUP BY
        de.caravan_id
),
Civ_Trade_Stats AS (
    SELECT
        cts.civilization_type,
        COUNT(cts.caravan_id) AS total_caravans,
        SUM(cts.caravan_trade_value) AS total_trade_value,
        SUM(cts.caravan_trade_balance) AS trade_balance,
        CORR(cts.caravan_trade_value,
            COALESCE(cds.caravan_relationship_change, 0)) AS diplomatic_correlation
    FROM
        Caravan_Trade_Stats cts
    LEFT JOIN
        Caravan_Diplomacy_Stats cds ON cds.caravan_id = cts.caravan_id
    GROUP BY
        cts.civilization_type
),
Overall_Civ_Stats AS (
    SELECT
        COUNT(civ.civilization_type) AS total_trading_partners,
        SUM(civ.total_trade_value) AS all_time_trade_value,
        SUM(civ.trade_balance) AS all_time_trade_balance
    FROM
        Civ_Trade_Stats civ
),
Caravan_Traded_Goods AS (
    SELECT DISTINCT
        cg.goods_id,
        cg.caravan_id,
        cg.material_type,
        cg.quantity,
        cg.value,
        cg.original_product_id,
        (CASE WHEN cg.goods_id IN tt.fortress_items THEN 'Export'
            ELSE 'Import'
        END) AS trade_direction
    FROM
        Caravan_Goods cg
    JOIN
        Trade_Transactions tt ON tt.caravan_id = cg.caravan_id
            AND (cg.goods_id IN tt.fortress_items OR cg.goods_id IN tt.caravan_items)
),
Caravan_Goods_Stats AS (
    SELECT
        ctg.material_type,
        SUM(CASE WHEN ctg.trade_direction = 'Export'
            THEN ctg.value * ctg.quantity ELSE 0 END) AS export_value,
        SUM(CASE WHEN ctg.trade_direction = 'Import'
            THEN ctg.value * ctg.quantity ELSE 0 END) AS import_value,
        SUM(CASE WHEN ctg.trade_direction = 'Import'
            THEN ctg.quantity ELSE 0 END) AS total_imported,
        COUNT(DISTINCT CASE WHEN ctg.trade_direction = 'Import'
            THEN c.civilization_type END) AS import_diversity
    FROM
        Caravan_Traded_Goods ctg
    JOIN
        Caravans c ON c.caravan_id = ctg.caravan_id
    GROUP BY
        ctg.material_type
),
Fortress_Supply AS (
    SELECT
        r.type AS material_type,
        SUM(fr.quantity) AS fortress_quantity
    FROM
        Fortress_Resources fr
    JOIN
        Resources r ON r.resource_id = fr.resource_id
    GROUP BY
        material_type
),
Import_Dependency AS (
    SELECT
        cgs.material_type,
        cgs.total_imported,
        cgs.import_diversity,
        cgs.total_imported * (cgs.total_imported::DECIMAL
            / (cgs.total_imported + COALESCE(fs.fortress_quantity, 0)))
            / NULLIF(cgs.import_diversity, 0) AS dependency_score
    FROM
        Caravan_Goods_Stats cgs
    LEFT JOIN
        Fortress_Supply fs ON fs.material_type = cgs.material_type
    WHERE
        cgs.total_imported > 0
),
Workshop_Product_Output AS (
    SELECT
        wp.product_id,
        SUM(wp.quantity) AS produced_quantity
    FROM
        Workshop_Products wp
    GROUP BY
        wp.product_id
),
Product_Exports AS (
    SELECT
        ctg.original_product_id AS product_id,
        SUM(ctg.quantity) AS exported_quantity,
        SUM(ctg.value * ctg.quantity) AS export_revenue
    FROM
        Caravan_Traded_Goods ctg
    WHERE
        ctg.trade_direction = 'Export'
    GROUP BY
        ctg.original_product_id
),
Export_Stats AS (
    SELECT
        w.type AS workshop_type,
        p.type AS product_type,
        COALESCE(SUM(pe.exported_quantity), 0)::DECIMAL /
            NULLIF(SUM(wpo.produced_quantity), 0) * 100 AS export_ratio,
        SUM(pe.export_revenue)::DECIMAL /
            NULLIF(SUM(p.value * pe.exported_quantity), 0) AS avg_markup
    FROM
        Products p
    JOIN
        Workshops w ON w.workshop_id = p.workshop_id
    LEFT JOIN
        Workshop_Product_Output wpo ON wpo.product_id = p.product_id
    LEFT JOIN
        Product_Exports pe ON pe.product_id = p.product_id
    GROUP BY
        workshop_type, product_type
),
Quarterly_Trade AS (
    SELECT
        EXTRACT(YEAR FROM tt.date) AS trade_year,
        EXTRACT(QUARTER FROM tt.date) AS trade_quarter,
        SUM(tt.value) AS quarterly_value,
        COALESCE(SUM(
            CASE WHEN tt.balance_direction = 'Export' THEN tt.value
                WHEN tt.balance_direction = 'Import' THEN -tt.value
            END
        ), 0) AS quarterly_balance,
        COUNT(DISTINCT c.civilization_type) AS trade_diversity
    FROM
        Trade_Transactions tt
    JOIN
        Caravans c ON c.caravan_id = tt.caravan_id
    GROUP BY
        trade_year, trade_quarter
)
SELECT
    ocs.total_trading_partners,
    ocs.all_time_trade_value,
    ocs.all_time_trade_balance,

    -- Trade metrics
    JSON_OBJECT(
        'civilization_trade_data', (
            SELECT JSON_ARRAYAGG(JSON_OBJECT(
                'civilization_type', civ.civilization_type,
                'total_caravans', civ.total_caravans,
                'total_trade_value', civ.total_trade_value,
                'trade_balance', civ.trade_balance,
                'trade_relationship', (
                    CASE WHEN civ.trade_balance > 0 THEN 'Favorable'
                        WHEN civ.trade_balance < 0 THEN 'Unfavorable'
                        ELSE 'Neutral'
                    END
                ),
                'diplomatic_correlation', ROUND(civ.diplomatic_correlation, 2),
                'caravan_ids', (
                    SELECT JSON_ARRAYAGG(c.caravan_id)
                    FROM Caravans c
                    WHERE c.civilization_type = civ.civilization_type
                )
            ))
            FROM Civ_Trade_Stats civ
        )
    ) AS civilization_data,

    -- Impact of each type of goods on the economy
    JSON_OBJECT(
        'goods_economy_impact', (
            SELECT JSON_ARRAYAGG(JSON_OBJECT(
                'material_type', cgs.material_type,
                'export_value', cgs.export_value,
                'import_value', cgs.import_value,
                'net_value', cgs.export_value - cgs.import_value
            ))
            FROM Caravan_Goods_Stats cgs
        )
    ) AS goods_econommy_impact,

    -- Import dependencies
    JSON_OBJECT(
        'resource_dependency', (
            SELECT JSON_ARRAYAGG(JSON_OBJECT(
                'material_type', id.material_type,
                'dependency_score', ROUND(id.dependency_score, 2),
                'total_imported', id.total_imported,
                'import_diversity', id.import_diversity,
                'resource_ids', (
                    SELECT JSON_ARRAYAGG(r.resource_id)
                    FROM Resources r
                    WHERE r.type = id.material_type
                )
            ))
            FROM Import_Dependency id
        )
    ) AS critical_import_dependencies,

    -- Export effectiveness of workshops
    JSON_OBJECT(
        'export_effectiveness', (
            SELECT JSON_ARRAYAGG(JSON_OBJECT(
                'workshop_type', es.workshop_type,
                'product_type', es.product_type,
                'export_ratio', ROUND(es.export_ratio, 2),
                'avg_markup', ROUND(es.avg_markup, 2),
                'workshop_ids', (
                    SELECT JSON_ARRAYAGG(DISTINCT w.workshop_id)
                    FROM Workshops w
                    JOIN Products p ON p.workshop_id = w.workshop_id
                    WHERE w.type = es.workshop_type
                        AND p.type = es.product_type
                )
            ))
            FROM Export_Stats es
        )
    ) AS export_effectiveness,

    -- Trade stats over time
    JSON_OBJECT(
        'trade_growth', (
            SELECT JSON_ARRAYAGG(JSON_OBJECT(
                'year', qt.trade_year,
                'quarter', qt.trade_quarter,
                'quarterly_value', qt.quarterly_value,
                'quarterly_balance', qt.quarterly_balance,
                'trade_diversity', qt.trade_diversity
            ))
            FROM Quarterly_Trade qt
        )
    ) AS trade_timeline
FROM
    Overall_Civ_Stats ocs;
