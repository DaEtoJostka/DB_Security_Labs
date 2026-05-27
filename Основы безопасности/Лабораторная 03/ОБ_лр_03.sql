\set ON_ERROR_STOP on

DROP ROLE IF EXISTS user_scram;
DROP ROLE IF EXISTS user_md5;
DROP ROLE IF EXISTS user_alice;
DROP ROLE IF EXISTS labpeer;

ALTER SYSTEM SET password_encryption = 'scram-sha-256';
SELECT pg_reload_conf();

SET password_encryption = 'scram-sha-256';
CREATE ROLE user_scram LOGIN PASSWORD 'TrustTemp!2026';

SET password_encryption = 'md5';
CREATE ROLE user_md5 LOGIN PASSWORD 'LegacyMd5!2026' VALID UNTIL '2026-03-20';

SET password_encryption = 'scram-sha-256';
CREATE ROLE user_alice LOGIN PASSWORD 'AliceScram!2026';
CREATE ROLE labpeer LOGIN;

SELECT
    rolname,
    CASE
        WHEN rolpassword IS NULL THEN 'NO PASSWORD'
        WHEN rolpassword LIKE 'md5%' THEN 'MD5'
        WHEN rolpassword LIKE 'SCRAM-SHA-256$%' THEN 'SCRAM-SHA-256'
        ELSE 'OTHER'
    END AS password_type,
    rolvaliduntil
FROM pg_authid
WHERE rolname IN ('user_scram', 'user_md5', 'user_alice', 'labpeer')
ORDER BY rolname;

SET password_encryption = 'scram-sha-256';
ALTER ROLE user_md5 PASSWORD 'StrongScram!2026' VALID UNTIL '2027-03-20';

SELECT
    rolname,
    CASE
        WHEN rolpassword LIKE 'SCRAM-SHA-256$%' THEN 'SCRAM-SHA-256'
        WHEN rolpassword LIKE 'md5%' THEN 'MD5'
        WHEN rolpassword IS NULL THEN 'NO PASSWORD'
        ELSE 'OTHER'
    END AS password_type_after_migration,
    rolvaliduntil
FROM pg_authid
WHERE rolname IN ('user_md5')
ORDER BY rolname;
