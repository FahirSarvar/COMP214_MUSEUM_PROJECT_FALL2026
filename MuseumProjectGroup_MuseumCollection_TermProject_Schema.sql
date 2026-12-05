-- =====================================================================
-- COMP214 - Advanced Database Concepts (Section 001) - Term Project
-- File:     MuseumProjectGroup_MuseumCollection_TermProject_Schema.sql
-- Group:    Museum Project Group
-- Members:  Fahir Mokhammad Sarvar - 301250745
--           Jens Lagrolla - 301135807
--           Pedro Bilhalva Oliveira - 301541005
-- Database: Oracle 23ai
-- =====================================================================


-- =====================================================================
-- 1. DROP EXISTING OBJECTS (safe to run on a clean or existing schema)
-- =====================================================================

DROP PACKAGE   IF EXISTS pkg_museum;
DROP PROCEDURE IF EXISTS sp_show_room_pieces;
DROP PROCEDURE IF EXISTS sp_move_piece;
DROP FUNCTION  IF EXISTS fn_count_room_pieces;
DROP FUNCTION  IF EXISTS fn_creator_full_name;
DROP FUNCTION  IF EXISTS fn_room_space_per_piece;
DROP FUNCTION  IF EXISTS fn_count_by_era;

DROP SEQUENCE  IF EXISTS seq_room_id;
DROP SEQUENCE  IF EXISTS seq_piece_id;
DROP SEQUENCE  IF EXISTS seq_inventory;

DROP TABLE     IF EXISTS piece_audit   CASCADE CONSTRAINTS;
DROP TABLE     IF EXISTS piece         CASCADE CONSTRAINTS;
DROP TABLE     IF EXISTS room          CASCADE CONSTRAINTS;
DROP TABLE     IF EXISTS museum        CASCADE CONSTRAINTS;
DROP TABLE     IF EXISTS address       CASCADE CONSTRAINTS;
DROP TABLE     IF EXISTS accessibility CASCADE CONSTRAINTS;
DROP TABLE     IF EXISTS creator       CASCADE CONSTRAINTS;


-- =====================================================================
-- 2. TABLES AND CONSTRAINTS
-- =====================================================================

CREATE TABLE creator (
    id         NUMBER(10)   CONSTRAINT pk_creator PRIMARY KEY,
    first_name VARCHAR2(50) NOT NULL,
    last_name  VARCHAR2(50) NOT NULL,
    birth_date DATE
);

CREATE TABLE accessibility (
    id          NUMBER(10)    CONSTRAINT pk_accessibility PRIMARY KEY,
    name        VARCHAR2(50)  NOT NULL CONSTRAINT uq_accessibility_name UNIQUE,
    description VARCHAR2(255)
);

CREATE TABLE address (
    id            NUMBER(10)   CONSTRAINT pk_address PRIMARY KEY,
    street_number NUMBER(2)    NOT NULL,
    street_name   VARCHAR2(50) NOT NULL,
    zip_code      VARCHAR2(6)  NOT NULL,
    state         VARCHAR2(2),
    country       VARCHAR2(50) NOT NULL,
    coordinate_x  NUMBER(3),
    coordinate_y  NUMBER(3)
);

CREATE TABLE museum (
    id                  NUMBER(10)    CONSTRAINT pk_museum PRIMARY KEY,
    name                VARCHAR2(255) NOT NULL,
    address_id          NUMBER(10)    CONSTRAINT fk_museum_address REFERENCES address (id),
    year_built          DATE          NOT NULL,
    accessibility_id    NUMBER(10)    CONSTRAINT fk_museum_accessibility REFERENCES accessibility (id),
    max_capacity        NUMBER(6),
    total_room          NUMBER(2),
    architectural_style VARCHAR2(50)
);

CREATE TABLE room (
    id           NUMBER(7)     CONSTRAINT pk_room PRIMARY KEY,
    name         VARCHAR2(255) NOT NULL,
    museum_id    NUMBER(10)    CONSTRAINT fk_room_museum REFERENCES museum (id),
    total_pieces NUMBER(3),
    room_area    NUMBER(3),
    room_height  NUMBER(3)
);

CREATE TABLE piece (
    id             NUMBER(10)    CONSTRAINT pk_piece PRIMARY KEY,
    title          VARCHAR2(255) NOT NULL,
    creator_id     NUMBER(10)    CONSTRAINT fk_piece_creator REFERENCES creator (id),
    category       VARCHAR2(50)  NOT NULL,
    description    VARCHAR2(255),
    room_id        NUMBER(7)     CONSTRAINT fk_piece_room REFERENCES room (id),
    archive_status BOOLEAN       NOT NULL,
    era            VARCHAR2(50),
    inventory_no   NUMBER(8)     CONSTRAINT uq_piece_inventory UNIQUE,
    CONSTRAINT ck_piece_era CHECK (
        era IN (
            'Renaissance', 'Baroque', 'Romanticism', 'Neoclassicism',
            'Impressionism', 'Surrealism', 'Dutch Golden Age',
            'Modern', 'Contemporary', 'Medieval', 'Edo', 'Roman'
        )
    )
);

-- Audit table written to by trg_piece_audit
CREATE TABLE piece_audit (
    id                 NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_piece_audit PRIMARY KEY,
    piece_id           NUMBER(10) NOT NULL,
    old_room_id        NUMBER(7),
    new_room_id        NUMBER(7),
    old_archive_status BOOLEAN,
    new_archive_status BOOLEAN,
    changed_by         VARCHAR2(128) DEFAULT USER,
    changed_at         TIMESTAMP     DEFAULT SYSTIMESTAMP
);


-- =====================================================================
-- 3. SEQUENCES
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
-- 4. INDEXES (on frequently searched columns)
-- =====================================================================

-- Supports looking up all pieces in a specific room (used by sp_show_room_pieces / count_room_pieces)
CREATE INDEX idx_piece_room ON piece (room_id);

-- Supports searching/counting pieces by era (used by fn_count_by_era / catalog filter)
CREATE INDEX idx_piece_era  ON piece (era);


-- =====================================================================
-- 5. SAMPLE DATA
-- =====================================================================

-- 5.1 accessibility (lookup table, 6 rows)
INSERT INTO accessibility VALUES (1, 'Fully Accessible',      'Step-free entry, elevators on every floor, accessible washrooms.');
INSERT INTO accessibility VALUES (2, 'Wheelchair Accessible', 'Step-free main entrance and elevators; wheelchairs on loan at the front desk.');
INSERT INTO accessibility VALUES (3, 'Audio Guide Support',   'Audio guides, large-print labels and tactile tours for visitors with visual or hearing needs.');
INSERT INTO accessibility VALUES (4, 'Sensory-Friendly',      'Quiet hours, sensory maps and low-stimulation spaces.');
INSERT INTO accessibility VALUES (5, 'Partially Accessible',  'Main galleries accessible; some upper floors reachable by stairs only.');
INSERT INTO accessibility VALUES (6, 'Limited Access',        'Historic building with restricted step-free routes; assistance on request.');

-- 5.2 address (10 rows)
INSERT INTO address VALUES (1,  99, 'Rue de Rivoli',            '75001',  NULL, 'France',         49,   2);
INSERT INTO address VALUES (2,  44, 'Great Russell Street',     'WC1B3D', NULL, 'United Kingdom', 52,   0);
INSERT INTO address VALUES (3,  82, 'Fifth Avenue',             '10028',  'NY', 'United States',  41, -74);
INSERT INTO address VALUES (4,   6, 'Piazzale degli Uffizi',    '50122',  NULL, 'Italy',          44,  11);
INSERT INTO address VALUES (5,  28, 'Calle de Ruiz de Alarcon', '28014',  NULL, 'Spain',          40,  -4);
INSERT INTO address VALUES (6,   1, 'Museumstraat',             '1071XX', NULL, 'Netherlands',    52,   5);
INSERT INTO address VALUES (7,   1, 'Viale Vaticano',           '00120',  NULL, 'Vatican City',   42,  12);
INSERT INTO address VALUES (8,   6, 'Constitution Avenue NW',   '20565',  'DC', 'United States',  39, -77);
INSERT INTO address VALUES (9,  10, 'Queens Park',              'M5S2C6', 'ON', 'Canada',         44, -79);
INSERT INTO address VALUES (10, 13, 'Ueno Park',                '110871', NULL, 'Japan',          36, 140);

-- 5.3 creator (10 rows)
INSERT INTO creator VALUES (1,  'Leonardo',               'da Vinci',   DATE '1452-04-15');
INSERT INTO creator VALUES (2,  'Paolo',                  'Veronese',   DATE '1528-01-01');
INSERT INTO creator VALUES (3,  'Eugene',                 'Delacroix',  DATE '1798-04-26');
INSERT INTO creator VALUES (4,  'Theodore',               'Gericault',  DATE '1791-09-26');
INSERT INTO creator VALUES (5,  'Jacques-Louis',          'David',      DATE '1748-08-30');
INSERT INTO creator VALUES (6,  'Jean-Auguste-Dominique', 'Ingres',     DATE '1780-08-29');
INSERT INTO creator VALUES (7,  'Johannes',               'Vermeer',    DATE '1632-10-31');
INSERT INTO creator VALUES (8,  'Rembrandt',              'van Rijn',   DATE '1606-07-15');
INSERT INTO creator VALUES (9,  'Georges',                'de La Tour', DATE '1593-03-14');
INSERT INTO creator VALUES (10, 'Michelangelo',           'Caravaggio', DATE '1571-09-29');

-- 5.4 museum (10 rows; Louvre has 14 rooms = 12 initial + 2 sequence rooms below)
INSERT INTO museum VALUES (1,  'Louvre Museum',                  1,  DATE '1793-01-01', 2, 30000, 14, 'Renaissance / Classical');
INSERT INTO museum VALUES (2,  'British Museum',                 2,  DATE '1753-06-07', 1, 25000,  0, 'Greek Revival');
INSERT INTO museum VALUES (3,  'The Metropolitan Museum of Art', 3,  DATE '1870-04-13', 1, 28000,  0, 'Beaux-Arts');
INSERT INTO museum VALUES (4,  'Uffizi Gallery',                 4,  DATE '1581-01-01', 5, 12000,  0, 'Renaissance');
INSERT INTO museum VALUES (5,  'Museo del Prado',                5,  DATE '1819-11-19', 2, 15000,  0, 'Neoclassical');
INSERT INTO museum VALUES (6,  'Rijksmuseum',                    6,  DATE '1800-05-31', 1, 16000,  0, 'Gothic / Renaissance Revival');
INSERT INTO museum VALUES (7,  'Vatican Museums',                7,  DATE '1506-01-14', 3, 24000,  0, 'Renaissance / Baroque');
INSERT INTO museum VALUES (8,  'National Gallery of Art',        8,  DATE '1937-03-24', 4, 18000,  0, 'Neoclassical');
INSERT INTO museum VALUES (9,  'Royal Ontario Museum',           9,  DATE '1914-03-19', 1, 14000,  0, 'Deconstructivist / Romanesque');
INSERT INTO museum VALUES (10, 'Tokyo National Museum',          10, DATE '1872-03-10', 6, 13000,  0, 'Imperial Crown / Western');

-- 5.5 room (12 initial rows)
INSERT INTO room VALUES (1,  'Salle des Etats',              1, 2, 840, 8);
INSERT INTO room VALUES (2,  'Salle Mollien',                1, 2, 600, 9);
INSERT INTO room VALUES (3,  'Salle Daru',                   1, 2, 650, 9);
INSERT INTO room VALUES (4,  'Grande Galerie',               1, 2, 900, 10);
INSERT INTO room VALUES (5,  'Dutch and Flemish Gallery',    1, 3, 450, 6);
INSERT INTO room VALUES (6,  'French 17th Century Gallery',  1, 1, 380, 6);
INSERT INTO room VALUES (7,  'Winged Victory Staircase',     1, 0, 300, 12);
INSERT INTO room VALUES (8,  'Venus de Milo Gallery',        1, 0, 320, 7);
INSERT INTO room VALUES (9,  'Galerie d''Apollon',           1, 0, 500, 11);
INSERT INTO room VALUES (10, 'Egyptian Antiquities Hall',    1, 0, 700, 6);
INSERT INTO room VALUES (11, 'Cour Marly',                   1, 0, 800, 15);
INSERT INTO room VALUES (12, 'Medieval Louvre Moat',         1, 0, 400, 5);

-- 5.6 piece (12 initial rows; archive_status: FALSE = on display, TRUE = archived)
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (1,  'Mona Lisa',                          1,  'Painting', 'Portrait of Lisa Gherardini painted in the early 1500s.',      1, FALSE, 'Renaissance');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (2,  'The Wedding Feast at Cana',          2,  'Painting', 'Enormous banquet scene painted in 1563.',                      1, FALSE, 'Renaissance');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (3,  'Liberty Leading the People',         3,  'Painting', 'Allegory of the July Revolution of 1830.',                     2, FALSE, 'Romanticism');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (4,  'The Raft of the Medusa',             4,  'Painting', 'Dramatic 1819 painting of shipwreck survivors.',               2, FALSE, 'Romanticism');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (5,  'The Coronation of Napoleon',         5,  'Painting', 'Ceremonial painting of the 1804 coronation.',                  3, FALSE, 'Neoclassicism');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (6,  'Grande Odalisque',                   6,  'Painting', 'Reclining nude painted in 1814.',                              3, FALSE, 'Neoclassicism');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (7,  'The Virgin of the Rocks',            1,  'Painting', 'Altarpiece showing the Virgin, infant Christ and angel.',      4, FALSE, 'Renaissance');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (8,  'Death of the Virgin',                10, 'Painting', 'Caravaggio altarpiece, c. 1606.',                              4, FALSE, 'Baroque');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (9,  'The Lacemaker',                      7,  'Painting', 'Small intimate scene of a woman making lace, c. 1670.',        5, FALSE, 'Dutch Golden Age');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (10, 'The Astronomer',                     7,  'Painting', 'Scholar studying a celestial globe, 1668.',                    5, FALSE, 'Dutch Golden Age');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (11, 'Bathsheba at Her Bath',              8,  'Painting', 'Rembrandt''s 1654 painting. Currently in storage.',            5, TRUE,  'Dutch Golden Age');
INSERT INTO piece (id, title, creator_id, category, description, room_id, archive_status, era)
VALUES (12, 'The Cheat with the Ace of Diamonds', 9,  'Painting', 'Candlelit card-game scene from the 1630s.',                    6, FALSE, 'Baroque');

-- 5.7 Additional sample data inserted using sequences (seq_room_id & seq_piece_id)
INSERT INTO room (id, name, museum_id, room_area, total_pieces)
VALUES (seq_room_id.NEXTVAL, 'Modern Sculpture Hall', 1, 240, 3);

INSERT INTO piece (id, title, category, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Bronze Torso',    'Sculpture', 'Modern',       seq_room_id.CURRVAL, FALSE);

INSERT INTO piece (id, title, category, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Steel Spiral',    'Sculpture', 'Modern',       seq_room_id.CURRVAL, FALSE);

INSERT INTO piece (id, title, category, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Marble Fragment', 'Sculpture', 'Contemporary', seq_room_id.CURRVAL, TRUE);

INSERT INTO room (id, name, museum_id, room_area, total_pieces)
VALUES (seq_room_id.NEXTVAL, 'Textile Gallery', 1, 180, 2);

INSERT INTO piece (id, title, category, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Woven Tapestry',  'Textile',   'Medieval',     seq_room_id.CURRVAL, FALSE);

INSERT INTO piece (id, title, category, era, room_id, archive_status)
VALUES (seq_piece_id.NEXTVAL, 'Silk Kimono',     'Textile',   'Edo',          seq_room_id.CURRVAL, FALSE);

-- 5.8 Populate inventory numbers on all pieces using seq_inventory (sequence in UPDATE)
UPDATE piece
   SET inventory_no = seq_inventory.NEXTVAL
 WHERE inventory_no IS NULL;

COMMIT;


-- =====================================================================
-- 6. STANDALONE FUNCTIONS
-- =====================================================================

-- Pieces in a room (optionally only those on display)
CREATE OR REPLACE FUNCTION fn_count_room_pieces (
    p_room_id        IN room.id%TYPE,
    p_only_displayed IN VARCHAR2 DEFAULT 'N'
) RETURN NUMBER
IS
    v_count  NUMBER;
    v_exists NUMBER;
    e_room_not_found EXCEPTION;
BEGIN
    SELECT COUNT(*) INTO v_exists FROM room WHERE id = p_room_id;
    IF v_exists = 0 THEN
        RAISE e_room_not_found;
    END IF;

    SELECT COUNT(*) INTO v_count
      FROM piece
     WHERE room_id = p_room_id
       AND (p_only_displayed = 'N' OR archive_status = FALSE);

    RETURN v_count;
EXCEPTION
    WHEN e_room_not_found THEN
        RAISE_APPLICATION_ERROR(-20010, 'Room ID ' || p_room_id || ' does not exist.');
END fn_count_room_pieces;
/

-- Creator full name
CREATE OR REPLACE FUNCTION fn_creator_full_name (
    p_creator_id IN creator.id%TYPE
) RETURN VARCHAR2
IS
    v_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
      FROM creator
     WHERE id = p_creator_id;

    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20011, 'Creator ID ' || p_creator_id || ' does not exist.');
END fn_creator_full_name;
/

-- Area per displayed piece in a room (m2 per piece) - calls fn_count_room_pieces
CREATE OR REPLACE FUNCTION fn_room_space_per_piece (
    p_room_id IN room.id%TYPE
) RETURN NUMBER
IS
    v_area      room.room_area%TYPE;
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
CREATE OR REPLACE FUNCTION fn_count_by_era (
    p_era IN piece.era%TYPE
) RETURN NUMBER
IS
    v_count    NUMBER;
    e_null_era EXCEPTION;
BEGIN
    IF p_era IS NULL THEN
        RAISE e_null_era;
    END IF;

    SELECT COUNT(*) INTO v_count FROM piece WHERE era = p_era;
    RETURN v_count;
EXCEPTION
    WHEN e_null_era THEN
        RAISE_APPLICATION_ERROR(-20014, 'Era cannot be NULL.');
END fn_count_by_era;
/


-- =====================================================================
-- 7. STANDALONE PROCEDURES
-- =====================================================================

-- Explicit Cursor: lists all pieces in a room
CREATE OR REPLACE PROCEDURE sp_show_room_pieces (
    p_room_id IN room.id%TYPE
)
IS
    v_room_name room.name%TYPE;
    v_count     NUMBER := 0;
    e_no_pieces EXCEPTION;

    CURSOR c_pieces IS
        SELECT id, title, era
          FROM piece
         WHERE room_id = p_room_id;

    v_piece c_pieces%ROWTYPE;
BEGIN
    SELECT name INTO v_room_name
      FROM room
     WHERE id = p_room_id;

    DBMS_OUTPUT.PUT_LINE('Room: ' || v_room_name);

    OPEN c_pieces;
    LOOP
        FETCH c_pieces INTO v_piece;
        EXIT WHEN c_pieces%NOTFOUND;

        v_count := v_count + 1;
        DBMS_OUTPUT.PUT_LINE(v_piece.id || ' - ' || v_piece.title || ' (' || v_piece.era || ')');
    END LOOP;
    CLOSE c_pieces;

    IF v_count = 0 THEN
        RAISE e_no_pieces;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total pieces: ' || v_count);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'Room ID ' || p_room_id || ' does not exist.');
    WHEN e_no_pieces THEN
        RAISE_APPLICATION_ERROR(-20002, 'No pieces found in room ' || v_room_name || '.');
END sp_show_room_pieces;
/

-- Validated DML: moves an unarchived piece to an existing room
CREATE OR REPLACE PROCEDURE sp_move_piece (
    p_piece_id    IN piece.id%TYPE,
    p_new_room_id IN room.id%TYPE
)
IS
    v_title      piece.title%TYPE;
    v_archived   piece.archive_status%TYPE;
    v_room_count NUMBER;

    e_piece_archived EXCEPTION;
    e_room_not_found EXCEPTION;
BEGIN
    SELECT title, archive_status INTO v_title, v_archived
      FROM piece
     WHERE id = p_piece_id;

    IF v_archived THEN
        RAISE e_piece_archived;
    END IF;

    SELECT COUNT(*) INTO v_room_count
      FROM room
     WHERE id = p_new_room_id;

    IF v_room_count = 0 THEN
        RAISE e_room_not_found;
    END IF;

    UPDATE piece
       SET room_id = p_new_room_id
     WHERE id = p_piece_id;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Moved "' || v_title || '" to room ' || p_new_room_id || '.');
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'Piece ID ' || p_piece_id || ' does not exist.');
    WHEN e_piece_archived THEN
        RAISE_APPLICATION_ERROR(-20004, 'Cannot move "' || v_title || '" because it is archived.');
    WHEN e_room_not_found THEN
        RAISE_APPLICATION_ERROR(-20005, 'Target room ID ' || p_new_room_id || ' does not exist.');
END sp_move_piece;
/


-- =====================================================================
-- 8. PACKAGE (SPECIFICATION AND BODY)
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_museum
IS
    -- Public (global) constants
    gc_all_pieces      CONSTANT VARCHAR2(1) := 'N';
    gc_displayed_only  CONSTANT VARCHAR2(1) := 'Y';

    -- Public (global) variables
    g_last_moved_piece piece.id%TYPE;
    g_last_room_shown  room.id%TYPE;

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

    FUNCTION get_operation_count RETURN NUMBER;
END pkg_museum;
/

CREATE OR REPLACE PACKAGE BODY pkg_museum
IS
    -- Private variable
    v_operation_count NUMBER := 0;

    -- Private subprograms
    PROCEDURE log_msg (p_msg IN VARCHAR2)
    IS
    BEGIN
        v_operation_count := v_operation_count + 1;
        DBMS_OUTPUT.PUT_LINE('[pkg_museum #' || v_operation_count || '] ' || p_msg);
    END log_msg;

    FUNCTION room_exists (p_room_id IN room.id%TYPE) RETURN BOOLEAN
    IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_count FROM room WHERE id = p_room_id;
        RETURN v_count > 0;
    END room_exists;

    -- Procedures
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
          FROM room
         WHERE id = p_room_id;

        log_msg('Room: ' || v_room_name);

        OPEN c_pieces;
        LOOP
            FETCH c_pieces INTO v_piece;
            EXIT WHEN c_pieces%NOTFOUND;

            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(v_piece.id || ' - ' || v_piece.title || ' (' || v_piece.era || ')');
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
          FROM piece
         WHERE id = p_piece_id;

        IF v_archived THEN
            RAISE e_piece_archived;
        END IF;

        IF NOT room_exists(p_new_room_id) THEN
            RAISE e_room_not_found;
        END IF;

        IF v_old_room = p_new_room_id THEN
            RAISE e_same_room;
        END IF;

        UPDATE piece
           SET room_id = p_new_room_id
         WHERE id = p_piece_id;

        COMMIT;
        g_last_moved_piece := p_piece_id;
        log_msg('Moved "' || v_title || '" from room ' || v_old_room || ' to room ' || p_new_room_id || '.');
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

    PROCEDURE set_archive_status (
        p_piece_id IN piece.id%TYPE,
        p_archived IN piece.archive_status%TYPE
    )
    IS
        v_piece     piece%ROWTYPE;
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

        UPDATE piece
           SET archive_status = p_archived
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

    -- Functions
    FUNCTION count_room_pieces (
        p_room_id        IN room.id%TYPE,
        p_only_displayed IN VARCHAR2 DEFAULT gc_all_pieces
    ) RETURN NUMBER
    IS
        v_count          NUMBER;
        e_invalid_flag   EXCEPTION;
        e_room_not_found EXCEPTION;
    BEGIN
        IF p_only_displayed NOT IN (gc_all_pieces, gc_displayed_only)
           OR p_only_displayed IS NULL THEN
            RAISE e_invalid_flag;
        END IF;

        IF NOT room_exists(p_room_id) THEN
            RAISE e_room_not_found;
        END IF;

        SELECT COUNT(*) INTO v_count
          FROM piece
         WHERE room_id = p_room_id
           AND (p_only_displayed = gc_all_pieces OR archive_status = FALSE);

        RETURN v_count;
    EXCEPTION
        WHEN e_invalid_flag THEN
            RAISE_APPLICATION_ERROR(-20013, 'Flag must be ''' || gc_all_pieces || ''' or ''' || gc_displayed_only || '''.');
        WHEN e_room_not_found THEN
            RAISE_APPLICATION_ERROR(-20010, 'Room ID ' || p_room_id || ' does not exist.');
    END count_room_pieces;

    FUNCTION creator_full_name (p_creator_id IN creator.id%TYPE)
        RETURN VARCHAR2
    IS
        v_first creator.first_name%TYPE;
        v_last  creator.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name INTO v_first, v_last
          FROM creator
         WHERE id = p_creator_id;

        RETURN v_first || ' ' || v_last;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20011, 'Creator ID ' || p_creator_id || ' does not exist.');
    END creator_full_name;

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

    FUNCTION count_by_era (p_era IN piece.era%TYPE)
        RETURN NUMBER
    IS
        v_count    NUMBER;
        e_null_era EXCEPTION;
    BEGIN
        IF p_era IS NULL THEN
            RAISE e_null_era;
        END IF;

        SELECT COUNT(*) INTO v_count FROM piece WHERE era = p_era;
        RETURN v_count;
    EXCEPTION
        WHEN e_null_era THEN
            RAISE_APPLICATION_ERROR(-20014, 'Era cannot be NULL.');
    END count_by_era;

    FUNCTION get_operation_count RETURN NUMBER
    IS
    BEGIN
        RETURN v_operation_count;
    END get_operation_count;

END pkg_museum;
/


-- =====================================================================
-- 9. TRIGGERS (created AFTER sample data so initial rows are not doubled)
-- =====================================================================

-- Business-rule trigger 1: keeps room.total_pieces in sync with piece
CREATE OR REPLACE TRIGGER trg_piece_room_count
AFTER INSERT OR DELETE OR UPDATE OF room_id ON piece
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        UPDATE room
           SET total_pieces = NVL(total_pieces, 0) + 1
         WHERE id = :NEW.room_id;
    ELSIF DELETING THEN
        UPDATE room
           SET total_pieces = GREATEST(NVL(total_pieces, 0) - 1, 0)
         WHERE id = :OLD.room_id;
    ELSIF NVL(:OLD.room_id, -1) <> NVL(:NEW.room_id, -1) THEN
        UPDATE room
           SET total_pieces = GREATEST(NVL(total_pieces, 0) - 1, 0)
         WHERE id = :OLD.room_id;
        UPDATE room
           SET total_pieces = NVL(total_pieces, 0) + 1
         WHERE id = :NEW.room_id;
    END IF;
END trg_piece_room_count;
/

-- Business-rule trigger 2: keeps museum.total_room in sync with room
CREATE OR REPLACE TRIGGER trg_room_museum_count
AFTER INSERT OR DELETE ON room
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        UPDATE museum
           SET total_room = NVL(total_room, 0) + 1
         WHERE id = :NEW.museum_id;
    ELSE
        UPDATE museum
           SET total_room = GREATEST(NVL(total_room, 0) - 1, 0)
         WHERE id = :OLD.museum_id;
    END IF;
END trg_room_museum_count;
/

-- Business-rule trigger 3: blocks future creator birth dates
CREATE OR REPLACE TRIGGER trg_creator_validate
BEFORE INSERT OR UPDATE OF birth_date ON creator
FOR EACH ROW
BEGIN
    IF :NEW.birth_date IS NOT NULL AND :NEW.birth_date > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20020, 'Birth date cannot be in the future.');
    END IF;
END trg_creator_validate;
/

-- Audit trigger: logs room moves and archive status changes into piece_audit
CREATE OR REPLACE TRIGGER trg_piece_audit
AFTER UPDATE OF room_id, archive_status ON piece
FOR EACH ROW
WHEN (NVL(OLD.room_id, -1) <> NVL(NEW.room_id, -1)
      OR OLD.archive_status <> NEW.archive_status)
BEGIN
    INSERT INTO piece_audit (
        piece_id, old_room_id, new_room_id,
        old_archive_status, new_archive_status
    )
    VALUES (
        :OLD.id, :OLD.room_id, :NEW.room_id,
        :OLD.archive_status, :NEW.archive_status
    );
END trg_piece_audit;
/
