-- =====================================================================
-- Package: pkg_museum
-- Groups the room/piece/creator procedures and functions into one unit.
-- =====================================================================

-- ---------------------------------------------------------------------
-- PACKAGE SPECIFICATION
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_museum
IS
    -- Public (global) constants: flags for fn_count_room_pieces
    gc_all_pieces      CONSTANT VARCHAR2(1) := 'N';
    gc_displayed_only  CONSTANT VARCHAR2(1) := 'Y';

    -- Public (global) variables: set by the package, readable by callers
    g_last_moved_piece piece.id%TYPE;        -- last piece moved by move_piece
    g_last_room_shown  room.id%TYPE;         -- last room listed by show_room_pieces

    -- Procedures
    PROCEDURE show_room_pieces (p_room_id IN room.id%TYPE);

    PROCEDURE move_piece (
        p_piece_id    IN piece.id%TYPE,
        p_new_room_id IN room.id%TYPE
    );

    PROCEDURE set_archive_status (
        p_piece_id IN piece.id%TYPE,
        p_archived IN piece.archive_status%TYPE
    );

    -- Functions
    FUNCTION count_room_pieces (
        p_room_id        IN room.id%TYPE,
        p_only_displayed IN VARCHAR2 DEFAULT gc_all_pieces
    ) RETURN NUMBER;

    FUNCTION creator_full_name (p_creator_id IN creator.id%TYPE)
        RETURN VARCHAR2;

    FUNCTION room_space_per_piece (p_room_id IN room.id%TYPE)
        RETURN NUMBER;

    FUNCTION count_by_era (p_era IN piece.era%TYPE)
        RETURN NUMBER;

    -- Returns how many package operations have run this session
    -- (reads the private counter in the body)
    FUNCTION get_operation_count RETURN NUMBER;

END pkg_museum;
/

-- ---------------------------------------------------------------------
-- PACKAGE BODY
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY pkg_museum
IS
    -- ===== Private variable (not visible outside the body) =====
    v_operation_count NUMBER := 0;

    -- ===== Private subprograms (not declared in the spec) =====

    -- Prints a tagged message and counts the operation.
    PROCEDURE log_msg (p_msg IN VARCHAR2)
    IS
    BEGIN
        v_operation_count := v_operation_count + 1;
        DBMS_OUTPUT.PUT_LINE('[pkg_museum #' || v_operation_count || '] ' || p_msg);
    END log_msg;

    -- TRUE if the room exists. Used by move_piece and count_room_pieces.
    FUNCTION room_exists (p_room_id IN room.id%TYPE) RETURN BOOLEAN
    IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_count FROM room WHERE id = p_room_id;
        RETURN v_count > 0;
    END room_exists;

    -- =============================================================
    -- PROCEDURES
    -- =============================================================

    -- Lists every piece in a room using an explicit cursor.
    PROCEDURE show_room_pieces (p_room_id IN room.id%TYPE)
    IS
        v_room_name room.name%TYPE;
        v_count     NUMBER := 0;
        e_no_pieces EXCEPTION;

        CURSOR c_pieces IS
            SELECT id, title, era
            FROM piece
            WHERE room_id = p_room_id
            ORDER BY id;

        v_piece c_pieces%ROWTYPE;
    BEGIN
        SELECT name INTO v_room_name
        FROM room WHERE id = p_room_id;

        log_msg('Room: ' || v_room_name);

        OPEN c_pieces;
        LOOP
            FETCH c_pieces INTO v_piece;
            EXIT WHEN c_pieces%NOTFOUND;

            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(v_piece.id || ' - ' || v_piece.title
                                 || ' (' || v_piece.era || ')');
        END LOOP;
        CLOSE c_pieces;

        IF v_count = 0 THEN
            RAISE e_no_pieces;
        END IF;

        g_last_room_shown := p_room_id;
        DBMS_OUTPUT.PUT_LINE('Total pieces: ' || v_count);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'Room ID ' || p_room_id || ' does not exist.');
        WHEN e_no_pieces THEN
            RAISE_APPLICATION_ERROR(-20002, 'No pieces found in room ' || v_room_name || '.');
        WHEN OTHERS THEN
            IF c_pieces%ISOPEN THEN
                CLOSE c_pieces;
            END IF;
            RAISE;
    END show_room_pieces;

    -- Moves a piece to another room after validating both.
    PROCEDURE move_piece (
        p_piece_id    IN piece.id%TYPE,
        p_new_room_id IN room.id%TYPE
    )
    IS
        v_title    piece.title%TYPE;
        v_archived piece.archive_status%TYPE;
        v_old_room piece.room_id%TYPE;

        e_piece_archived EXCEPTION;
        e_room_not_found EXCEPTION;
        e_same_room      EXCEPTION;
    BEGIN
        SELECT title, archive_status, room_id
        INTO v_title, v_archived, v_old_room
        FROM piece WHERE id = p_piece_id;

        IF v_archived THEN
            RAISE e_piece_archived;
        END IF;

        IF NOT room_exists(p_new_room_id) THEN      -- private function
            RAISE e_room_not_found;
        END IF;

        IF v_old_room = p_new_room_id THEN
            RAISE e_same_room;
        END IF;

        UPDATE piece SET room_id = p_new_room_id
        WHERE id = p_piece_id;

        COMMIT;
        g_last_moved_piece := p_piece_id;
        log_msg('Moved "' || v_title || '" from room ' || v_old_room
                || ' to room ' || p_new_room_id || '.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20003, 'Piece ID ' || p_piece_id || ' does not exist.');
        WHEN e_piece_archived THEN
            RAISE_APPLICATION_ERROR(-20004, 'Cannot move "' || v_title || '" because it is archived.');
        WHEN e_room_not_found THEN
            RAISE_APPLICATION_ERROR(-20005, 'Target room ID ' || p_new_room_id || ' does not exist.');
        WHEN e_same_room THEN
            RAISE_APPLICATION_ERROR(-20006, '"' || v_title || '" is already in room ' || p_new_room_id || '.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END move_piece;

    -- Archives or un-archives a piece (fires trg_piece_audit).
    PROCEDURE set_archive_status (
        p_piece_id IN piece.id%TYPE,
        p_archived IN piece.archive_status%TYPE
    )
    IS
        v_piece  piece%ROWTYPE;
        e_no_change EXCEPTION;
        e_null_flag EXCEPTION;
    BEGIN
        IF p_archived IS NULL THEN
            RAISE e_null_flag;
        END IF;

        SELECT * INTO v_piece FROM piece WHERE id = p_piece_id;

        IF v_piece.archive_status = p_archived THEN
            RAISE e_no_change;
        END IF;

        UPDATE piece SET archive_status = p_archived
        WHERE id = p_piece_id;

        COMMIT;
        log_msg('"' || v_piece.title || '" is now '
                || CASE WHEN p_archived THEN 'archived' ELSE 'on display' END || '.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20007, 'Piece ID ' || p_piece_id || ' does not exist.');
        WHEN e_null_flag THEN
            RAISE_APPLICATION_ERROR(-20008, 'Archive status must be TRUE or FALSE, not NULL.');
        WHEN e_no_change THEN
            RAISE_APPLICATION_ERROR(-20009, '"' || v_piece.title || '" already has that archive status.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END set_archive_status;

    -- =============================================================
    -- FUNCTIONS
    -- =============================================================

    -- Pieces in a room (all, or only those on display).
    FUNCTION count_room_pieces (
        p_room_id        IN room.id%TYPE,
        p_only_displayed IN VARCHAR2 DEFAULT gc_all_pieces
    ) RETURN NUMBER
    IS
        v_count NUMBER;
    BEGIN
        IF p_only_displayed NOT IN (gc_all_pieces, gc_displayed_only)
           OR p_only_displayed IS NULL THEN
            RAISE_APPLICATION_ERROR(-20013, 'Flag must be ''' || gc_all_pieces
                                    || ''' or ''' || gc_displayed_only || '''.');
        END IF;

        IF NOT room_exists(p_room_id) THEN          -- private function
            RAISE_APPLICATION_ERROR(-20010, 'Room ID ' || p_room_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count
        FROM piece
        WHERE room_id = p_room_id
          AND (p_only_displayed = gc_all_pieces OR archive_status = FALSE);

        RETURN v_count;
    END count_room_pieces;

    -- Creator's first and last name.
    FUNCTION creator_full_name (p_creator_id IN creator.id%TYPE)
        RETURN VARCHAR2
    IS
        v_first creator.first_name%TYPE;
        v_last  creator.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name INTO v_first, v_last
        FROM creator WHERE id = p_creator_id;

        RETURN v_first || ' ' || v_last;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20011, 'Creator ID ' || p_creator_id || ' does not exist.');
    END creator_full_name;

    -- Room area (m2) per displayed piece; NULL if nothing is displayed.
    FUNCTION room_space_per_piece (p_room_id IN room.id%TYPE)
        RETURN NUMBER
    IS
        v_area      room.room_area%TYPE;
        v_displayed NUMBER;
    BEGIN
        SELECT room_area INTO v_area FROM room WHERE id = p_room_id;

        v_displayed := count_room_pieces(p_room_id, gc_displayed_only);

        IF v_displayed = 0 THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(v_area / v_displayed, 2);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Room ID ' || p_room_id || ' does not exist.');
    END room_space_per_piece;

    -- Pieces of a given era across the museum.
    FUNCTION count_by_era (p_era IN piece.era%TYPE)
        RETURN NUMBER
    IS
        v_count NUMBER;
    BEGIN
        IF p_era IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'Era cannot be NULL.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM piece WHERE era = p_era;
        RETURN v_count;
    END count_by_era;

    FUNCTION get_operation_count RETURN NUMBER
    IS
    BEGIN
        RETURN v_operation_count;                   -- private variable
    END get_operation_count;

END pkg_museum;
/


-- =====================================================================
-- TEST SCRIPT
-- Adjust the IDs / era below to match your sample data.
-- =====================================================================
SET SERVEROUTPUT ON;

-- 1. Public constants and functions
BEGIN
    DBMS_OUTPUT.PUT_LINE('All pieces in room 1:       '
        || pkg_museum.count_room_pieces(1));
    DBMS_OUTPUT.PUT_LINE('Displayed pieces in room 1: '
        || pkg_museum.count_room_pieces(1, pkg_museum.gc_displayed_only));
    DBMS_OUTPUT.PUT_LINE('m2 per displayed piece:     '
        || NVL(TO_CHAR(pkg_museum.room_space_per_piece(1)), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Creator 1:                  '
        || pkg_museum.creator_full_name(1));
    DBMS_OUTPUT.PUT_LINE('Renaissance pieces:         '
        || pkg_museum.count_by_era('Renaissance'));
END;
/

-- 2. Procedures (private log_msg / room_exists run inside these)
BEGIN
    pkg_museum.show_room_pieces(1);
    pkg_museum.move_piece(1, 2);
    pkg_museum.set_archive_status(1, TRUE);

    -- Public variables set by the package
    DBMS_OUTPUT.PUT_LINE('Last room shown:  ' || pkg_museum.g_last_room_shown);
    DBMS_OUTPUT.PUT_LINE('Last piece moved: ' || pkg_museum.g_last_moved_piece);

    -- Private counter, read through its public getter
    DBMS_OUTPUT.PUT_LINE('Operations so far: ' || pkg_museum.get_operation_count);
END;
/

-- 3. Error cases (each block should print its custom error)
BEGIN pkg_museum.show_room_pieces(9999);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN pkg_museum.move_piece(1, 3);        -- piece 1 was archived above
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE(SQLERRM); END;
/
BEGIN pkg_museum.move_piece(2, 9999);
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

-- 4. Proof that private members are hidden (expect PLS-00302)
-- BEGIN pkg_museum.log_msg('test'); END;
-- /

-- 5. Audit trail written by trg_piece_audit
SELECT * FROM piece_audit ORDER BY changed_at;
