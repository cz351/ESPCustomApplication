USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/******
Paramemters:
	. @projectid: D1 Project id defined upon project creation by Pingar, unique running number per project
Who will call:
	. called only by OTCrawler.exe immediate after project start (mult-threaded within a Task)
Purposes:
	. retrieve status = actived jobs from crawlprojectjob table, using @projectid as key
	. OTCrawler.exe will proceed to create .net Task for each active job
 ******/
CREATE   PROCEDURE [esp].[crawlprojectjob_queryactivejob]
  @projectid bigint,
  @returnresult NVARCHAR(200) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
    ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @session_id INT = @@SPID,
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;
    ------------------------------------------------------------
    -- Messages
    ------------------------------------------------------------

	DECLARE @Message_invalidParamter NVARCHAR(200) = 'Invalid parameter. projectid cannot be null.';
	DECLARE @Message_projectisresetting NVARCHAR(200) =
        N'Invalid project status. project is resetting, wait for the resetting job finished.';


    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
    DECLARE
        @spreturn     INT,
        @logmessage NVARCHAR(4000),
        @rowcount     INT = 0,
        @projectstatus NVARCHAR(50)
        ;

	--1.paramter validation
	IF @projectid IS NULL
	BEGIN
		SET @returnresult = @Message_invalidParamter;
		return -1;
	END

	------------------------------------------------------------
    -- 2. Check if project already exists (concurrency-safe)
    ------------------------------------------------------------
    SELECT @projectstatus = [status]
    FROM [esp].[crawlproject] WITH (UPDLOCK, HOLDLOCK)
    WHERE projectid = @projectid

    set @rowcount = @@ROWCOUNT;
    
    SET @logmessage = CONCAT(
             'query crawlproject table.', 
            'project id:', @projectid,
             ',status:', @projectstatus,
             ',rowcount:', @rowcount
        );

        EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;


    IF  @projectstatus = 'resetting' BEGIN
        SET @returnresult = @Message_projectisresetting;
        RETURN -1;
    END

	BEGIN TRY
	--2. select all fields from crawlprojectjob table with status = activated and projectid = @projecid
	-- returns created @projectid rows to caller
		SELECT 
		pj.[id],
		pj.[projectid],
		p.[sourcelocation],
		pj.[runningmode],
		pj.[foreign_index_id],
		pj.[nature],
		pj.[jobscript],
		pj.[datetimecreated],
		pj.[status],
		pj.[seqindex],
		pj.[runninginterval]
		FROM [esp].[crawlprojectjob] as pj
        INNER JOIN 
            [esp].[crawlproject] as p
            ON
            pj.projectid = p.projectid
		WHERE 
		pj.[projectid] = @projectid AND
		pj.[status] = 'activated'
		ORDER BY [seqindex]

        set @rowcount = @@ROWCOUNT;

        SET @logmessage = CONCAT(
             'query [esp].[crawlprojectjob] table.', 
             'project id:', @projectid,
             ',status:', @projectstatus,
             ',rowcount:', @rowcount
        );

	    EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
	 END TRY

    BEGIN CATCH
     IF XACT_STATE() <> 0
        ROLLBACK;

        DECLARE @errormessage NVARCHAR(4000) = ERROR_MESSAGE();
             SET @errormessage = CONCAT(
            'error_message: ', @errormessage,
            ' | error_number=', CAST(ERROR_NUMBER() AS NVARCHAR(10)),
            ' | error_line=',   CAST(ERROR_LINE()   AS NVARCHAR(10)),
            ' | error_proc=',   ISNULL(ERROR_PROCEDURE(), @proc)
        );
        EXEC @spreturn = srp.audit_insertlog @loglevel = @level_error, @procname = @proc, @message = @errormessage;       
        RETURN @spreturn * -1;
    END CATCH;
END
;

GO
