-- =====================================================================
-- COMP214 - Advanced Database Concepts (Section 001) - Term Project
-- File:     MuseumProjectGroup_MuseumCollection_TermProject_Demo.sql
-- Group:    Museum Project Group
-- Members:  Fahir Mokhammad Sarvar - 301250745
--           Jens Lagrolla - 301135807
--           Pedro Bilhalva Oliveira - 301541005
-- Database: Oracle 23ai
-- =====================================================================

SET SERVEROUTPUT ON;
SELECT USER AS connected_as, SYSDATE AS run_on FROM dual;


-- =====================================================================
-- 1. TABLES & POPULATED ROWS
-- =====================================================================

SELECT * FROM accessibility;
SELECT * FROM address;
SELECT * FROM creator;
SELECT * FROM museum;
SELECT * FROM room ORDER BY id;
SELECT * FROM piece ORDER BY id;
SELECT * FROM piece_audit;


-- =====================================================================
-- 2. CONSTRAINT VIOLATIONS (1 per constraint type)
-- =====================================================================

-- PRIMARY KEY violation (ORA-00001)
INSERT INTO creator VALUES (1, 'Duplicate', 'Artist', DATE '1600-01-01');

-- FOREIGN KEY violation (ORA-02291)
INSERT INTO room VALUES (999, 'Invalid Room', 9999, 0, 100, 5);

-- NOT NULL violation (ORA-01400)
INSERT INTO creator VALUES (999, NULL, 'NoFirstName', DATE '1600-01-01');

-- CHECK constraint violation (ORA-02290)
INSERT INTO piece (id, title, category, room_id, archive_status, era)
VALUES (999, 'Bad Era Piece', 'Painting', 1, FALSE, 'UnknownEra');

-- UNIQUE constraint violation (ORA-00001)
INSERT INTO accessibility VALUES (99, 'Fully Accessible', 'Duplicate name test');


-- =====================================================================
-- 3. SEQUENCES (INSERT and UPDATE)
-- =====================================================================

-- INSERT using sequences (seq_piece_id + seq_inventory)
INSERT INTO piece (id, title, category, era, room_id, archive_status, inventory_no)
VALUES (seq_piece_id.NEXTVAL, 'Glass Vessel', 'Glassware', 'Roman', 101, FALSE, seq_inventory.NEXTVAL);

-- UPDATE using a sequence (re-number Marble Fragment)
UPDATE piece
   SET inventory_no = seq_inventory.NEXTVAL
 WHERE title = 'Marble Fragment';

COMMIT;

-- Verify sequence results
SELECT sequence_name, last_number, increment_by
  FROM user_sequences
 WHERE sequence_name IN ('SEQ_ROOM_ID', 'SEQ_PIECE_ID', 'SEQ_INVENTORY');

SELECT id, title, room_id, inventory_no
  FROM piece
 WHERE title IN ('Glass Vessel', 'Marble Fragment')
 ORDER BY id;


-- =====================================================================
-- 4. INDEXES (queries supported by idx_piece_room and idx_piece_era)
-- =====================================================================

-- Uses idx_piece_room
SELECT id, title, category, era
  FROM piece
 WHERE room_id = 5;

-- Uses idx_piece_era
SELECT id, title, category, room_id
  FROM piece
 WHERE era = 'Renaissance';


-- =====================================================================
-- 5. TRIGGERS (Before -> DML -> After)
-- =====================================================================

-- 5A. Business-rule trigger: trg_piece_room_count + Audit trigger: trg_piece_audit
-- BEFORE
SELECT id, name, total_pieces FROM room WHERE id IN (1, 7) ORDER BY id;
SELECT * FROM piece_audit ORDER BY changed_at;

-- DML that fires both triggers (move Mona Lisa from Room 1 to Room 7)
UPDATE piece SET room_id = 7 WHERE id = 1;
COMMIT;

-- AFTER (Room 1 drops by 1, Room 7 increases by 1, and piece_audit logs the move)
SELECT id, name, total_pieces FROM room WHERE id IN (1, 7) ORDER BY id;
SELECT * FROM piece_audit ORDER BY changed_at;

-- Move Mona Lisa back to Room 1 so later demos start clean
UPDATE piece SET room_id = 1 WHERE id = 1;
COMMIT;

-- 5B. Business-rule trigger: trg_creator_validate (blocks future birth date)
INSERT INTO creator VALUES (999, 'Future', 'Artist', DATE '2099-01-01');


-- =====================================================================
-- 6. STANDALONE FUNCTIONS (Success & Failure)
-- =====================================================================

-- fn_creator_full_name: Success
SELECT fn_creator_full_name(1) AS creator_name FROM dual;
-- fn_creator_full_name: Failure (ORA-20011)
SELECT fn_creator_full_name(9999) FROM dual;

-- fn_room_space_per_piece (calls fn_count_room_pieces internally): Success
SELECT fn_room_space_per_piece(1) AS m2_per_piece FROM dual;
-- fn_room_space_per_piece: Failure (ORA-20012)
SELECT fn_room_space_per_piece(9999) FROM dual;

-- fn_count_room_pieces: Success
SELECT fn_count_room_pieces(5, 'Y') AS displayed_in_room_5 FROM dual;
-- fn_count_room_pieces: Failure (ORA-20010)
SELECT fn_count_room_pieces(9999) FROM dual;

-- fn_count_by_era: Success
SELECT fn_count_by_era('Renaissance') AS renaissance_count FROM dual;
-- fn_count_by_era: Failure (ORA-20014)
SELECT fn_count_by_era(NULL) FROM dual;


-- =====================================================================
-- 7. STANDALONE PROCEDURES (Success & Failure)
-- =====================================================================

-- sp_show_room_pieces: Success (Room 5 has 3 pieces)
EXEC sp_show_room_pieces(5);
-- sp_show_room_pieces: Failure (Room 7 is empty -> ORA-20002)
EXEC sp_show_room_pieces(7);

-- sp_move_piece: Success (Move Mona Lisa to Room 7)
EXEC sp_move_piece(1, 7);
-- sp_move_piece: Failure (Piece 11 is archived -> ORA-20004)
EXEC sp_move_piece(11, 7);

-- Reset Mona Lisa back to Room 1 before Package demo
EXEC sp_move_piece(1, 1);


-- =====================================================================
-- 8. PACKAGE: pkg_museum (Functions, Procedures, Global & Private items)
-- =====================================================================

-- 8A. Public constants and functions
BEGIN
    DBMS_OUTPUT.PUT_LINE('All pieces in room 1:       ' || pkg_museum.count_room_pieces(1));
    DBMS_OUTPUT.PUT_LINE('Displayed pieces in room 1: ' || pkg_museum.count_room_pieces(1, pkg_museum.gc_displayed_only));
    DBMS_OUTPUT.PUT_LINE('m2 per displayed piece:     ' || NVL(TO_CHAR(pkg_museum.room_space_per_piece(1)), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Creator 1:                  ' || pkg_museum.creator_full_name(1));
    DBMS_OUTPUT.PUT_LINE('Renaissance pieces:         ' || pkg_museum.count_by_era('Renaissance'));
END;
/

-- 8B. Procedures + global variables + private counter via getter
BEGIN
    pkg_museum.show_room_pieces(1);
    pkg_museum.move_piece(1, 2);
    pkg_museum.set_archive_status(1, TRUE);

    DBMS_OUTPUT.PUT_LINE('Last room shown:   ' || pkg_museum.g_last_room_shown);
    DBMS_OUTPUT.PUT_LINE('Last piece moved:  ' || pkg_museum.g_last_moved_piece);
    DBMS_OUTPUT.PUT_LINE('Operations so far: ' || pkg_museum.get_operation_count);
END;
/

-- 8C. Package error cases (failure paths)
BEGIN pkg_museum.show_room_pieces(9999);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN pkg_museum.move_piece(1, 3);              -- piece 1 was archived above
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN pkg_museum.move_piece(2, 9999);           -- room 9999 does not exist
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN pkg_museum.set_archive_status(1, TRUE);   -- already archived
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN DBMS_OUTPUT.PUT_LINE(pkg_museum.count_room_pieces(1, 'X'));
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN DBMS_OUTPUT.PUT_LINE(pkg_museum.creator_full_name(9999));
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/

-- 8D. Final audit trail written by trg_piece_audit
SELECT * FROM piece_audit ORDER BY changed_at;
