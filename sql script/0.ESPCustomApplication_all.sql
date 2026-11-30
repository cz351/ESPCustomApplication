-----------ESPCustomApplication-------------------------------------------------------------------------------------------
-----------core tables-------------------------------------------------------------------------------------------

SELECT * FROM [srp].[configuration]
SELECT * FROM [srp].[statuslist] order by id desc

SELECT * FROM [srp].[agentjobtemplate] order by id desc
SELECT * from [esp].[crawlprojectjob_template] order by id desc


SELECT * FROM [srp].[translog] order by id desc
SELECT * FROM [srp].[auditlog] order by id desc
SELECT * FROM [srp].[agentjob] order by id desc


SELECT * FROM [esp].[crawlproject] order by projectid desc
SELECT * FROM [esp].[crawlprojectjob_sourcelocation]
SELECT * from [esp].[crawlprojectjob] order by id desc

SELECT * FROM [esp].[crawlprojectjob_backlog] order by id desc
SELECT * FROM [esp].[crawlprojectjob_backlog_recrawl] order by id desc
SELECT * FROM [esp].[blacklisted_nodes]
SELECT * FROM [esp].[crawlprojectjob_transactiondetail] where projectid = 32 order by textlength desc
SELECT * FROM [esp].[crawlprojectjob_transaction] order by id desc
SELECT * FROM [esp].[staging_crawlprojectjob_backlog] order by id desc
SELECT * FROM [esp].[staging_crawlprojectjob_backlog_folder] order by folderid desc
SELECT * FROM [esp].[projectjob_transactiondetail] where projectid = '170' order by id desc


SELECT * from [esp].[archived_crawlprojectjob] 
SELECT * FROM [esp].[archived_crawlprojectjob_backlog] where sourcelocation = 2000
SELECT * FROM [esp].[archived_crawlprojectjob_transactiondetail]
SELECT * FROM [esp].[archived_projectjob_transactiondetail] order by id desc

--OpenText 
SELECT * from [OTCS].[otcs].[DVersData] WHERE DocID = 151959
SELECT * FROM [OTCS].[otcs].[DTree] WHERE dataid = 151959
SELECT * FROM [OTCS].[otcs].[DTree] WHERE VersionNum > 1
SELECT * FROM [OTCS].[otcs].[DTreeAncestors] WHERE dataid = 151959
-- 1 row [dataid/ancestorID] same with dataid
-- 1 row [dataid/ancestorID] with each parent folder id
-- 1 row [dataid/ancestorID] with the root ancestorID (e.g. 2000)

---clear DB
truncate table [srp].[auditlog];
truncate table [srp].[translog];
truncate table [esp].[staging_crawlprojectjob_backlog]
truncate table [esp].[staging_crawlprojectjob_backlog_folder] 
truncate table [esp].[archived_crawlprojectjob] 
truncate table [esp].[archived_crawlprojectjob_backlog]
truncate table [esp].[archived_crawlprojectjob_transactiondetail]
truncate table [esp].[archived_projectjob_transactiondetail]


truncate table [srp].[agentjob];
truncate table [esp].[crawlproject]
truncate table [esp].[crawlprojectjob_sourcelocation]
truncate table [esp].[crawlprojectjob]
truncate table [esp].[crawlprojectjob_backlog] 
truncate table [esp].[crawlprojectjob_backlog_recrawl]
truncate table [esp].[blacklisted_nodes]
truncate table [esp].[crawlprojectjob_transaction]

truncate table [esp].[crawlprojectjob_transactiondetail]
truncate table [esp].[archived_crawlprojectjob]
truncate table [esp].[archived_crawlprojectjob_backlog]
truncate table [esp].[archived_crawlprojectjob_transactiondetail]
truncate table [esp].[projectjob_transactiondetail] 

truncate table [esp].[crawlprojectjob_template]
truncate table [esp].[agentjobtemplate]

--re-build index
ALTER INDEX ALL ON [esp].[crawlprojectjob_transactiondetail]
REBUILD

ALTER INDEX ALL ON [esp].[crawlprojectjob_backlog] 
REBUILD
;

ALTER SCHEMA [srp] TRANSFER [opentext].[agentjob_updatejobstate_monitortable_opentext_dauditnew];

----------------------pingar db------------------------------------------------------------------------------
SELECT * FROM [project-171].[dbo].[SystemData]
update [project-171].[dbo].[SystemData] set Value = 1 000 000 000 where name = 'DocumentContentCache.SizeLimit' --5G
update [project-171].[dbo].[SystemData] set Value = 1 where name = 'CrawledItem.RetryLimit' -- no retry
update [project-171].[dbo].[SystemData] set Value = 2880 where name = 'DocumentContentCache.TTL' --48 hours


------backup DB----------
DECLARE @BackupFile NVARCHAR(4000);

SET @BackupFile =
    N'G:\db backup\ESPCustomApplication_' +
    CONVERT(NVARCHAR(8), GETDATE(), 112) + '_' +      -- yyyyMMdd
    REPLACE(CONVERT(NVARCHAR(8), GETDATE(), 108), ':', '') +
    N'.bak';

BACKUP DATABASE [ESPCustomApplication]
TO DISK = @BackupFile
WITH
    INIT,                   -- overwrite existing file
    NAME = N'ESPCustomApplication - Full Database Backup',
    SKIP,
    NOREWIND,
    NOUNLOAD,
    STATS = 10;
GO


--get sql agent - job_id
DECLARE @job_id UNIQUEIDENTIFIER;

SET @job_id = '$(ESCAPE_NONE(JOBID))';

PRINT @job_id;


----check if the agent job was interrupted by restart-----

SELECT *
FROM msdb.dbo.sysjobactivity
WHERE job_id = @job_id
  AND stop_execution_date IS NULL
  AND session_id <> (
        SELECT MAX(session_id) 
        FROM msdb.dbo.sysjobactivity
    );

--check if the job is running----
SELECT 
    j.name AS job_name,
    ja.start_execution_date,
    ja.stop_execution_date,
    CASE 
        WHEN ja.start_execution_date IS NOT NULL 
             AND ja.stop_execution_date IS NULL 
        THEN 'Running'
        ELSE 'Not Running'
    END AS job_status,
    j.*,
    ja.*
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobactivity ja 
    ON j.job_id = ja.job_id

USE msdb;
GO

SELECT 
    j.name AS job_name,
    ja.start_execution_date,
    ja.stop_execution_date,
    CASE 
        WHEN ja.start_execution_date IS NOT NULL 
             AND ja.stop_execution_date IS NULL 
        THEN 'Running'
        ELSE 'Not Running'
    END AS job_status
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobactivity ja 
    ON j.job_id = ja.job_id
WHERE j.name = 'Your Job Name'
  AND ja.session_id = (
        SELECT MAX(session_id) 
        FROM msdb.dbo.sysjobactivity
    );

    ---DB CPU
    WITH DB_CPU AS
(
    SELECT
        DB_NAME(CAST(pa.value AS INT)) AS DatabaseName,
        SUM(qs.total_worker_time) / 1000.0 AS CPU_ms
    FROM sys.dm_exec_query_stats qs
    CROSS APPLY sys.dm_exec_plan_attributes(qs.plan_handle) pa
    WHERE pa.attribute = 'dbid'
    GROUP BY CAST(pa.value AS INT)
)
SELECT
    DatabaseName,
    CPU_ms,
    CPU_ms * 100.0 /
        SUM(CPU_ms) OVER() AS CPU_Pct
FROM DB_CPU
ORDER BY CPU_ms DESC;


-- bufferpoolMB
SELECT
DB_NAME(database_id) AS DatabaseName,
COUNT(*) * 8 / 1024 AS BufferPoolMB
FROM sys.dm_os_buffer_descriptors
WHERE database_id <> 32767
GROUP BY database_id
ORDER BY BufferPoolMB DESC;



