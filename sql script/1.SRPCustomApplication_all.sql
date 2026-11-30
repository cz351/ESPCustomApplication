--core tables-------------------------------------------------------------------------------------------
SELECT * FROM [srp].[configuration]
SELECT * FROM [srp].[agentjobtemplate] order by id desc
SELECT * FROM [esp].[CurrentChanges] order by queuenumber desc
SELECT * FROM [esp].[PastChanges] order by queuenumber desc
SELECT * FROM [srp].[EmailMetadataEntry]
SELECT * FROM [srp].[EmailMetaDataAudit]

SELECT * FROM [srp].[auditlog] order by id desc
SELECT * FROM [srp].[agentjob] order by id desc



--linked server------------------------------------------------------------------------------------------
SELECT * FROM [LINKED_ESPCUSTOMAPPLICATION].[ESPCustomApplication].[esp].[projectjob_transactiondetail] 
SELECT * FROM [pingar].[v_linked_projectjob_transactiondetail]
SELECT * FROM [LINKED_OPENTEXT_OTCS].[OTCS].[otcs].[DTreeCore] 
---------------------------------------------------------------------------------------------------------
---clear DB
truncate table [esp].[TempXMLFromActivator];
truncate table [esp].[pastchanges];
truncate table [esp].[currentchanges];
truncate table [srp].[EmailMetaDataAudit]
truncate table [srp].[EmailMetaDataEntry]

truncate table [srp].[auditlog];
truncate table [srp].[translog];
truncate table [esp].[staging_crawlprojectjob_backlog]
truncate table [esp].[staging_crawlprojectjob_backlog_folder] 

truncate table [esp].[agentjobtemplate]

--Readers don’t block writers
--Deletes don’t block selects
ALTER DATABASE SRPCustomApplication
SET READ_COMMITTED_SNAPSHOT ON;


----------get all sp---------------
SELECT 
    SCHEMA_NAME(schema_id) AS [Schema],
    name AS [ProcedureName],
    create_date AS [CreatedDate],
    modify_date AS [LastModifiedDate]
FROM sys.procedures
ORDER BY modify_date DESC;

----- get sp count by schema------
SELECT 
    count (*),
    SCHEMA_NAME(schema_id) AS [Schema]
FROM sys.procedures
group by SCHEMA_NAME(schema_id);


USE master;
GO

ALTER DATABASE ESPCustomApplication
SET READ_COMMITTED_SNAPSHOT ON
WITH ROLLBACK IMMEDIATE;
GO

--------- RCSI & Snapshot
--------- a list of all active transactions that are currently using row versioning (Snapshot Isolation or Read Committed Snapshot Isolation (RCSI)), 
--------- along with how long they have been running in seconds
SELECT
    transaction_id,
    elapsed_time_seconds
FROM sys.dm_tran_active_snapshot_database_transactions;

--------- check whether db has enabled RCSI, ADR & Snapshot Isolation
SELECT
    log_reuse_wait_desc,
    name AS DatabaseName,
    is_read_committed_snapshot_on AS RCSI_Enabled,
    snapshot_isolation_state_desc AS SnapshotIsolationStatus,
    is_accelerated_database_recovery_on AS ADR
FROM sys.databases
ORDER BY name;


---------how much space each individual database is currently using inside the tempdb Version Store
SELECT 
    db_name (database_id), 
    reserved_page_count *8/1024 as versionstoreMB,
    reserved_space_kb
FROM  sys.dm_tran_version_store_space_usage
ORDER BY versionstoreMB DESC


---------total disk space currently allocated inside tempdb across 
SELECT
    -- Space used by row versioning.Snapshot Isolation, Read Committed Snapshot Isolation (RCSI), and online index rebuild data.
    version_store_reserved_page_count * 8 / 1024.0 AS VersionStoreMB,
    -- Space used by SQL Server's engine internals, Hash joins, sort operations, spool files, and large intermediate query results.
    internal_object_reserved_page_count * 8 / 1024.0 AS InternalObjectsMB,
    -- Space created directly by user operations, Local and global temporary tables (#temp, ##temp), table variables (@table), and temporary indexes.
    user_object_reserved_page_count * 8 / 1024.0 AS UserObjectsMB
FROM tempdb.sys.dm_db_file_space_usage;

--check active transaction - long running
DBCC OPENTRAN;


----------Long running query----------
SELECT
    r.session_id,
    r.status,
    r.start_time,
    DATEDIFF(SECOND, r.start_time, SYSDATETIME()) AS running_seconds,
    r.command,
    r.cpu_time,
    r.total_elapsed_time,
    r.reads,
    r.writes,
    r.logical_reads,
    r.wait_type,
    r.wait_time,
    r.blocking_session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    DB_NAME(r.database_id) AS database_name,
    SUBSTRING(
        t.text,
        (r.statement_start_offset / 2) + 1,
        CASE
            WHEN r.statement_end_offset = -1
                THEN DATALENGTH(t.text)
            ELSE (r.statement_end_offset - r.statement_start_offset) / 2
        END + 1
    ) AS running_statement
FROM sys.dm_exec_requests r
JOIN sys.dm_exec_sessions s
    ON r.session_id = s.session_id
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE s.is_user_process = 1
ORDER BY running_seconds DESC;


ALTER INDEX ALL ON [esp].[crawlprojectjob_transactiondetail]
REBUILD;


-------check table allocated size
EXEC sp_MSforeachtable
'EXEC sp_spaceused ''?''';

------get rowcount for all tables within a database --------
SELECT
    s.name AS schema_name,
    t.name AS table_name,
    SUM(p.rows) AS row_count
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
JOIN sys.partitions p ON t.object_id = p.object_id
WHERE p.index_id IN (0,1)
GROUP BY s.name, t.name
ORDER BY row_count DESC;


--get all columns
SELECT
    s.name  AS schema_name,
    t.name  AS table_name,
    c.column_id,
    c.name  AS column_name,
    ty.name AS data_type,
    CASE
        WHEN ty.name IN ('nvarchar','nchar') AND c.max_length > 0
            THEN c.max_length / 2
        ELSE c.max_length
    END AS max_length,
    c.precision,
    c.scale,
    c.is_nullable,
    c.is_identity,
    c.is_computed,
    dc.definition AS default_definition
FROM sys.tables t
JOIN sys.schemas s
    ON t.schema_id = s.schema_id
JOIN sys.columns c
    ON t.object_id = c.object_id
JOIN sys.types ty
    ON c.user_type_id = ty.user_type_id
LEFT JOIN sys.default_constraints dc
    ON c.default_object_id = dc.object_id
ORDER BY
    s.name,
    t.name,
    c.column_id;

---deadlock 
SELECT 
    r.session_id AS Victim_SPID,
    r.blocking_session_id AS Blocker_SPID,
    r.wait_type,
    r.wait_time / 1000 AS WaitTimeSeconds,
    -- Get the SQL text the victim is trying to run
    v_txt.text AS Victim_SQL,
    -- Get the SQL text the blocker is running (or last ran)
    b_txt.text AS Blocker_SQL,
    DB_NAME(r.database_id) AS DatabaseName
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) AS v_txt
LEFT JOIN sys.dm_exec_connections c ON r.blocking_session_id = c.session_id
OUTER APPLY sys.dm_exec_sql_text(c.most_recent_sql_handle) AS b_txt
WHERE r.blocking_session_id <> 0;


---current execution details, wait status, and blocking information for the exact session running the query
   SELECT 
    session_id,
    status,
    wait_type,
    wait_time,
    blocking_session_id,
    cpu_time,
    logical_reads
FROM sys.dm_exec_requests
WHERE session_id <> @@SPID -- Exclude your current query
AND session_id > 50;     -- Exclude background system processes

-- detects active database blocking by filtering for any query that is currently frozen and waiting for another session to release a resource (such as a lock on a table or row)
SELECT
    r.session_id,
    r.blocking_session_id,
    r.wait_type,
    r.wait_time,
    r.command,
    DB_NAME(r.database_id) AS DatabaseName
FROM sys.dm_exec_requests r
WHERE r.blocking_session_id <> 0; -- skips all smoothly running queries and isolates only the victims of blocking


--historical diagnostic information regarding internal server-level errors and exceptions recorded by the SQL Server engine
SELECT * 
FROM sys.dm_os_ring_buffers
WHERE ring_buffer_type LIKE '%ERROR%'
ORDER BY timestamp DESC;

--decklogck related error log
EXEC xp_readerrorlog 0, 1, N'deadlock';

--3.2 Test readonly route is working
SELECT *
FROM LS_AG_ReadOnly.master.sys.dm_exec_connections
WHERE session_id = @@SPID;




------backup SRPCustomApplication DB----------
DECLARE @BackupFile NVARCHAR(4000);

SET @BackupFile =
    N'F:\db backup\SRPCustomApplication_' +
    CONVERT(NVARCHAR(8), GETDATE(), 112) + '_' +      -- yyyyMMdd
    REPLACE(CONVERT(NVARCHAR(8), GETDATE(), 108), ':', '') +
    N'.bak';

BACKUP DATABASE [SRPCustomApplication]
TO DISK = @BackupFile
WITH
    INIT,                   -- overwrite existing fileCD 
    NAME = N'SRPCustomApplication - Full Database Backup',
    SKIP,
    NOREWIND,
    NOUNLOAD,
    STATS = 10;
GO

------backup ESPCustomApplication DB---------------------------------------------------------
DECLARE @BackupFile NVARCHAR(4000);

SET @BackupFile =
    N'G:\db backup\ESPCustomApplication_' +
    CONVERT(NVARCHAR(8), GETDATE(), 112) + '_' +      -- yyyyMMdd
    REPLACE(CONVERT(NVARCHAR(8), GETDATE(), 108), ':', '') +
    N'.bak';

BACKUP DATABASE [ESPCustomApplication]
TO DISK = @BackupFile
WITH
    INIT,                   -- overwrite existing fileCD 
    NAME = N'SRPCustomApplication - Full Database Backup',
    SKIP,
    NOREWIND,
    NOUNLOAD,
    STATS = 10;
GO
