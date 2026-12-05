-- Pieces in a room (optionally only those on display)
CREATE OR REPLACE FUNCTION fn_count_room_pieces (
    p_room_id IN room.id%TYPE,
    p_only_displayed IN VARCHAR2 DEFAULT 'N'
) RETURN NUMBER
IS
    v_count NUMBER;
    v_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_exists FROM room WHERE id = p_room_id;
    IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20010, 'Room ID ' || p_room_id || ' does not exist.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM piece
    WHERE room_id = p_room_id
      AND (p_only_displayed = 'N' OR archive_status = FALSE);
    RETURN v_count;
END fn_count_room_pieces;
/

-- Creator full name
CREATE OR REPLACE FUNCTION fn_creator_full_name (p_creator_id IN creator.id%TYPE)
RETURN VARCHAR2
IS
    v_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM creator WHERE id = p_creator_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20011, 'Creator ID ' || p_creator_id || ' does not exist.');
END fn_creator_full_name;
/

-- Area per displayed piece in a room (m2 per piece)
CREATE OR REPLACE FUNCTION fn_room_space_per_piece (p_room_id IN room.id%TYPE)
RETURN NUMBER
IS
    v_area room.room_area%TYPE;
    v_displayed NUMBER;
BEGIN
    SELECT room_area INTO v_area FROM room WHERE id = p_room_id;
    v_displayed := fn_count_room_pieces(p_room_id, 'Y');
    IF v_displayed = 0 THEN
        RETURN NULL;
    END IF;
    RETURN ROUND(v_area / v_displayed, 2);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20012, 'Room ID ' || p_room_id || ' does not exist.');
END fn_room_space_per_piece;
/

-- Pieces by era across the museum
CREATE OR REPLACE FUNCTION fn_count_by_era (p_era IN piece.era%TYPE)
RETURN NUMBER
IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM piece WHERE era = p_era;
    RETURN v_count;
END fn_count_by_era;
/

-- total_pieces sync with pieces

CREATE OR REPLACE TRIGGER trg_piece_room_count
AFTER INSERT OR DELETE OR UPDATE OF room_id ON piece
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        UPDATE room SET total_pieces = NVL(total_pieces, 0) + 1
        WHERE id = :NEW.room_id;
    ELSIF DELETING THEN
        UPDATE room SET total_pieces = GREATEST(NVL(total_pieces, 0) - 1, 0)
        WHERE id = :OLD.room_id;
    ELSIF NVL(:OLD.room_id, -1) <> NVL(:NEW.room_id, -1) THEN
        UPDATE room SET total_pieces = GREATEST(NVL(total_pieces, 0) - 1, 0)
        WHERE id = :OLD.room_id;
        UPDATE room SET total_pieces = NVL(total_pieces, 0) + 1
        WHERE id = :NEW.room_id;
    END IF;
END trg_piece_room_count;
/

-- total_room sync

CREATE OR REPLACE TRIGGER trg_room_museum_count
AFTER INSERT OR DELETE ON room
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        UPDATE museum SET total_room = NVL(total_room, 0) + 1
        WHERE id = :NEW.museum_id;
    ELSE
        UPDATE museum SET total_room = GREATEST(NVL(total_room, 0) - 1, 0)
        WHERE id = :OLD.museum_id;
    END IF;
END trg_room_museum_count;
/

-- birth date

CREATE OR REPLACE TRIGGER trg_creator_validate
BEFORE INSERT OR UPDATE OF birth_date ON creator
FOR EACH ROW
BEGIN
    IF :NEW.birth_date IS NOT NULL AND :NEW.birth_date > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20020, 'Birth date cannot be in the future.');
    END IF;
END trg_creator_validate;
/

CREATE TABLE piece_audit (
    id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    piece_id NUMBER(10) NOT NULL,
    old_room_id NUMBER(7),
    new_room_id NUMBER(7),
    old_archive_status BOOLEAN,
    new_archive_status BOOLEAN,
    changed_by VARCHAR2(128) DEFAULT USER,
    changed_at TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- audit for piece moving/archiving with a new table

CREATE OR REPLACE TRIGGER trg_piece_audit
AFTER UPDATE OF room_id, archive_status ON piece
FOR EACH ROW
WHEN (NVL(OLD.room_id, -1) <> NVL(NEW.room_id, -1)
      OR OLD.archive_status <> NEW.archive_status)
BEGIN
    INSERT INTO piece_audit (piece_id, old_room_id, new_room_id,
                             old_archive_status, new_archive_status)
    VALUES (:OLD.id, :OLD.room_id, :NEW.room_id,
            :OLD.archive_status, :NEW.archive_status);
END trg_piece_audit;
/