-- =====================================================================
-- Sequences for the museum project
--   seq_room_id    : generates room IDs
--   seq_piece_id   : generates piece IDs
--   seq_inventory  : generates inventory numbers (used in an UPDATE)
-- START WITH values sit above typical sample-data IDs so they don't
-- collide. Raise them if your existing IDs go higher.
-- =====================================================================

CREATE SEQUENCE seq_room_id
    START WITH 100
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

CREATE SEQUENCE seq_piece_id
    START WITH 1000
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

CREATE SEQUENCE seq_inventory
    START WITH 50001
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;


-- =====================================================================
-- 1. INSERT sample data using the sequences
--    NEXTVAL makes a new ID; CURRVAL reuses the room ID just made,
--    so the pieces land in the new room without hard-coding its ID.
--    trg_room_museum_count and trg_piece_room_count keep the counts.
-- =====================================================================

INSERT INTO room (id, name, museum_id, room_area, total_pieces)
VALUES (seq_room_id.NEXTVAL, 'Modern Sculpture Hall', 1, 240, 0);

INSERT INTO piece (id, title, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Bronze Torso', 'Modern', seq_room_id.CURRVAL, FALSE);

INSERT INTO piece (id, title, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Steel Spiral', 'Modern', seq_room_id.CURRVAL, FALSE);

INSERT INTO piece (id, title, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Marble Fragment', 'Contemporary', seq_room_id.CURRVAL, TRUE);

INSERT INTO room (id, name, museum_id, room_area, total_pieces)
VALUES (seq_room_id.NEXTVAL, 'Textile Gallery', 1, 180, 0);

INSERT INTO piece (id, title, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Woven Tapestry', 'Medieval', seq_room_id.CURRVAL, FALSE);

INSERT INTO piece (id, title, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Silk Kimono', 'Edo', seq_room_id.CURRVAL, FALSE);

COMMIT;


-- =====================================================================
-- 2. UPDATE tables using a sequence
--    Add an inventory number column, then fill it for every piece.
--    NEXTVAL in the SET clause gives each row its own number.
-- =====================================================================

ALTER TABLE piece ADD (inventory_no NUMBER(8) UNIQUE);

UPDATE piece
SET inventory_no = seq_inventory.NEXTVAL
WHERE inventory_no IS NULL;

COMMIT;

-- Later inserts can take a number in the same statement
INSERT INTO piece (id, title, era, room_id, archive_status, inventory_no)
VALUES (seq_piece_id.NEXTVAL, 'Glass Vessel', 'Roman', seq_room_id.CURRVAL,
        FALSE, seq_inventory.NEXTVAL);

-- Re-number a piece that gets re-catalogued (e.g. after restoration)
UPDATE piece
SET inventory_no = seq_inventory.NEXTVAL
WHERE title = 'Marble Fragment';

COMMIT;


-- =====================================================================
-- 3. Check the results
-- =====================================================================

SELECT sequence_name, last_number, increment_by
FROM user_sequences
WHERE sequence_name IN ('SEQ_ROOM_ID', 'SEQ_PIECE_ID', 'SEQ_INVENTORY');

SELECT r.id AS room_id, r.name, r.total_pieces,
       p.id AS piece_id, p.title, p.era, p.archive_status, p.inventory_no
FROM room r
JOIN piece p ON p.room_id = r.id
WHERE r.id >= 100
ORDER BY r.id, p.id;

SELECT id, title, inventory_no FROM piece ORDER BY inventory_no;


-- =====================================================================
-- Cleanup (only if you need to re-run the script)
-- =====================================================================
-- ALTER TABLE piece DROP COLUMN inventory_no;
-- DELETE FROM piece WHERE id >= 1000;
-- DELETE FROM room  WHERE id >= 100;
-- DROP SEQUENCE seq_room_id;
-- DROP SEQUENCE seq_piece_id;
-- DROP SEQUENCE seq_inventory;
