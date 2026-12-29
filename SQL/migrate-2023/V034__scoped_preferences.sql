-- Sparse, server-validated settings. Leave existing saves and legacy columns intact.
ALTER TABLE `ss13_player_preferences`
    ADD COLUMN `player_settings` LONGTEXT DEFAULT NULL,
    ADD CONSTRAINT `chk_player_settings_object` CHECK (
        `player_settings` IS NULL OR (JSON_VALID(`player_settings`) AND JSON_TYPE(`player_settings`) = 'OBJECT')
    );

ALTER TABLE `ss13_characters`
    ADD COLUMN `character_settings` LONGTEXT DEFAULT NULL,
    ADD CONSTRAINT `chk_character_settings_object` CHECK (
        `character_settings` IS NULL OR (JSON_VALID(`character_settings`) AND JSON_TYPE(`character_settings`) = 'OBJECT')
    );
