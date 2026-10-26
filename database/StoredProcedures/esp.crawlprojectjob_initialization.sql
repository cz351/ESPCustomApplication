USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
Parameters:
    @projectid
        D1 Project ID defined upon project creation by Pingar
        (unique running number per project)

    @sourcelocations
        Comma-separated list of source locations defined in D1 portal
        Example: '100,1001'

Caller:
    OTCrawler.exe
    - Invoked immediately after project start
    - Multi-threaded (per task)

Purpose:
    Initializes the crawlprojectjob table with three running modes:
        1. index              (SQL table, activated)
        2. incremental_index  (Legacy API, deactivated)
        3. pingar_reindex     (SQL table, deactivated)

Scenarios:
    - Project already exists → skip initialization
    - Project does not exist → initialize entries

Notes:
*/

CREATE PROCEDURE [esp].[crawlprojectjob_initialization_maxsource]
    @projectid       BIGINT,
    @sourcelocations NVARCHAR(MAX),
    @returnresult    NVARCHAR(200) = NULL OUTPUT
AS
BEGIN
    --SET XACT_ABORT ON;
    SET NOCOUNT OFF; -- Required to return affected row count to crawler ExecuteNonQuery()
        ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;

    ------------------------------------------------------------
    -- Messages
    ------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. projectid or sourcelocations both are required.';

    DECLARE @Message_projectisresetting NVARCHAR(200) =
        N'Invalid project status. project is resetting, wait for the resetting job finished.';

    DECLARE @Message_projectAlreadyExists NVARCHAR(200) =
        N'initialization not required. projectid already exist in crawlprojectjob table.';

    DECLARE @Message_invalidSourceLocation   NVARCHAR(200) =
        N'Invalid sourcelocation. sourcelocation cannot be null or empty.';
     ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
     DECLARE 
        @runningstatus_started  NVARCHAR(50) = 'index_started',
        @runningstatus_running  NVARCHAR(50) = 'index_running',
        @runningstatus_finished  NVARCHAR(50) = 'index_finished'

    DECLARE
        @spreturn     INT,
        @projectstatus NVARCHAR(50),
        @project_current_sourcelocations NVARCHAR(4000),
        @logmessage NVARCHAR(4000),
        @rowcount     INT = 0;
    
    ------------------------------------------------------------
    -- 1. Parameter validation
    ------------------------------------------------------------
    IF @projectid IS NULL
       OR ISNULL(@sourcelocations, N'') = N''
    BEGIN
        SET @returnresult = @Message_invalidParamters;
        RETURN -1;
    END;

    ------------------------------------------------------------
    -- 2. Check if project already exists (concurrency-safe)
    ------------------------------------------------------------

    SELECT 
            @projectstatus = [status],
            @project_current_sourcelocations = [sourcelocation]
        FROM [esp].[crawlproject] WITH (UPDLOCK, HOLDLOCK)
        WHERE projectid = @projectid

    set @rowcount = @@ROWCOUNT;
    
    IF  @projectstatus = 'resetting' BEGIN
        SET @returnresult = @Message_projectisresetting;
        RETURN -1;
    END
    
    ------------------------------------------------------------
    -- 2. Check if project already exists (concurrency-safe)
    ------------------------------------------------------------
    IF @rowcount = 1
    BEGIN
        SET @returnresult = @Message_projectAlreadyExists;

         IF @project_current_sourcelocations <> @sourcelocations BEGIN
            --INSERT INTO [esp].[crawlprojectjob_sourcelocation] with latest new 
            --SELECT TRY_CAST(value AS BIGINT) AS sourcelocation
            --FROM STRING_SPLIT(@sourcelocations, ',')
            PRINT 'TO DO'
         end

                -- Return existing active rows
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
                WHERE pj.projectid = @projectid
                  AND pj.[status] = 'activated'
                ORDER BY [seqindex];

                SET @rowcount = @@ROWCOUNT

                   SET @logmessage = CONCAT(
                    'no record created. return existing project to the request.', 
                    ', @@projectid:', @projectid,
                    ', rowcount:', @rowcount
                );

       EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
        RETURN @rowcount;
    END;

    ------------------------------------------------------------
    -- 3. Insert crawl project jobs and agent jobs
    ------------------------------------------------------------
    BEGIN TRY
        BEGIN TRAN;

            --------------------------------------------------------
        -- create project record
        -- Insert into [esp].[crawlproject] table
        --------------------------------------------------------
        INSERT INTO [esp].[crawlproject]
        (
            [projectid],
            [sourcelocation],
            [status]
        )
        VALUES
        (
            @projectid,
            @sourcelocations,
            'created'
        )

         --------------------------------------------------------
        -- Split sourcelocation list
        -- Insert into [esp].[crawlprojectjob_sourcelocation] table
        --------------------------------------------------------
       
        INSERT INTO [esp].[crawlprojectjob_sourcelocation]
        (
            projectid,
            sourcelocation
        )
        SELECT DISTINCT
            @projectid,
            sl.sourcelocation
        FROM
        (
            SELECT TRY_CAST(value AS BIGINT) AS sourcelocation
            FROM STRING_SPLIT(@sourcelocations, ',')
        ) sl
        WHERE sl.sourcelocation IS NOT NULL;

        SELECT @rowcount = COUNT(*)
        FROM [esp].[crawlprojectjob_sourcelocation]
        WHERE projectid = @projectid;

        IF @rowcount = 0
        BEGIN
            SET @returnresult = @Message_invalidSourceLocation;
           
           ROLLBACK  TRAN;
            RETURN -1;
        END;

        DECLARE @insertedjobs TABLE
        (
            crawlprojectjob_id BIGINT
        );
        --------------------------------------------------------
        -- Insert crawl project job records from template
        --------------------------------------------------------
        INSERT INTO [esp].[crawlprojectjob]
        (
            projectid,
            runningmode,
            foreign_index_id,
            nature,
            datajobname,
            jobscript,
            status,
            seqindex,
            runninginterval,
            runningstatus
        )
        --OUTPUT inserted.id INTO @insertedjobs
        SELECT
            @projectid,
            t.runningmode,
            t.foreign_index_id,
            t.nature,
            t.datajobname,
            t.jobscript,
            t.status,
            t.seqindex,
            t.runninginterval,
            t.runningstatus
        FROM esp.crawlprojectjob_template AS t
        WHERE t.[status] = 'activated';

        set @rowcount = @@ROWCOUNT

        --------------------------------------------------------
        -- Create SQL Agent jobs for activated SQL sources
          IF @rowcount > 0 
          BEGIN
                EXEC @spreturn = [esp].[crawlprojectjob_initialization_createagentjob]
                @projectid = @projectid,
                @returnresult   = @returnresult OUTPUT;	
                
                 SET @logmessage = CONCAT(
                'return from [esp].[crawlprojectjob_initialization_createagentjob].',
                ',@spreturn:', @spreturn,
                ',@returnresult:',@returnresult
                );
                EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc, @message = @logmessage;
          END
        
        COMMIT TRAN ;
        --------------------------------------------------------
        -- Return initialized active records
        --------------------------------------------------------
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
            WHERE pj.projectid = @projectid
              AND pj.[status] = 'activated'
            ORDER BY [seqindex];

        RETURN @@ROWCOUNT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRAN ;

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
END;

GO
