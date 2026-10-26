USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_full]
(
    @crawlprojectjob_id BIGINT,
    @sourcelocation BIGINT,
    @returnresult NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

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

    --------------------------------------------------------------------
    -- Messages
    --------------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. crawlprojectjob_id cannot be null or <= 0.';

    --------------------------------------------------------------------
    -- Working variables
    --------------------------------------------------------------------
    DECLARE
        @spreturn     INT,
        @rowcount INT = 0,
        @logmessage NVARCHAR(4000),
        @projectid BIGINT,
        @resetbacklogfromsourcelocation BIT
        ;
    --------------------------------------------------------------------
    -- Resolve crawl project context
    --------------------------------------------------------------------
    SELECT
        @projectid = projectid,
        @resetbacklogfromsourcelocation = ISNULL(resetbacklogfromsourcelocation, 0)
    FROM esp.crawlprojectjob
    WHERE id = @crawlprojectjob_id;

    IF @projectid IS NULL
    BEGIN
        SET @returnresult = N'crawlprojectjob_id not found';
        RETURN -1;
    END;

    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY
         ----------------------------------------------------------------
        -- Step 1: check if the sourelocation already been used by other project
        ----------------------------------------------------------------
        EXEC @spreturn =
            [esp].[crawlprojectjob_preparebacklog_checkbacklog_sourcelocation]
                @crawlprojectjob_id = @crawlprojectjob_id,
                @sourcelocation = @sourcelocation,
                @returnresult = @returnresult OUTPUT;
        
          SET @logmessage =
                'return from [esp].[crawlprojectjob_preparebacklog_checkbacklog_sourcelocation]. '
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N',projectid=' + CAST(@projectid AS NVARCHAR(20))  
                + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                + N', returnresult=' +  ISNULL(@returnresult,'')
                ;
          EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

          IF @spreturn > 0 BEGIN
            SET @returnresult = N'source location is being used by other project, no initialization required';
            RETURN 0;
          END 
        ----------------------------------------------------------------
        -- Step 1: Clear staging
        ----------------------------------------------------------------
        EXEC @spreturn =
            [esp].[crawlprojectjob_preparebacklog_clearstaging]
                @crawlprojectjob_id = @crawlprojectjob_id,
				@agentjob_id = @crawlprojectjob_id,
                @returnresult = @returnresult OUTPUT;

            SET @logmessage =
                N'return from [esp].[crawlprojectjob_preparebacklog_clearstaging]. '
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N',projectid=' + CAST(@projectid AS NVARCHAR(20))  
                + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                + N', returnresult=' + ISNULL(@returnresult,'')
                ;
          EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

        IF @spreturn < 0
            THROW 50001, 'Step failed: esp.crawlprojectjob_preparebacklog_clearstaging', 1;

        ----------------------------------------------------------------
        -- Step 2: reset data if required
        ----------------------------------------------------------------
        IF @resetbacklogfromsourcelocation = 1 BEGIN
            EXEC @spreturn =
                [esp].[crawlprojectjob_preparebacklog_resetbacklog]
                @crawlprojectjob_id = @crawlprojectjob_id,
                @sourcelocation = @sourcelocation,
                @returnresult = @returnresult OUTPUT;

                SET @logmessage =
                    N'return from [esp].[crawlprojectjob_preparebacklog_resetbacklog]. '
                    + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                    + N',projectid=' + CAST(@projectid AS NVARCHAR(20))
                    + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                    + N', returnresult=' + ISNULL(@returnresult,'') 
                    ;
             EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
        END
        ELSE BEGIN
                SET @logmessage =
                    N'no backlog reset required. '
                    + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                    + N',projectid=' + CAST(@projectid AS NVARCHAR(20))
                    ;
             EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
        END

        ----------------------------------------------------------------
        -- Step 3: Load data
        ----------------------------------------------------------------
        EXEC @spreturn =
                [opentext].[crawlprojectjob_populatebacklog_initilization_data]
                @crawlprojectjob_id = @crawlprojectjob_id,
                @sourcelocation = @sourcelocation,
                @returnresult = @returnresult OUTPUT;
      
          SET @logmessage =
                    N'return from [esp].[crawlprojectjob_populatebacklog_initilization_data]. '
                    + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                    + N',projectid=' + CAST(@projectid AS NVARCHAR(20))
                    + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                    + N', returnresult=' + ISNULL(@returnresult,'') 
                    ;           
           EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
        

        IF @spreturn = 0
        BEGIN
            SET @returnresult = 'no record found. initialization not required';
            RETURN 0;
        END

        IF @spreturn < 0
            THROW 50001, 'Step failed: esp.crawlprojectjob_populatebacklog_initilization_data', 1;

        ----------------------------------------------------------------
        -- Step 4: Update latest from OpenText
        -- not required for 1st initilization
        ----------------------------------------------------------------

        ----------------------------------------------------------------
        -- Step 5: Resolve D1 location - build location field
        ----------------------------------------------------------------
        EXEC @spreturn =
            [opentext].[crawlprojectjob_preparebacklog_d1location]
                @crawlprojectjob_id = @crawlprojectjob_id,
				@agentjob_id = @crawlprojectjob_id,
                @returnresult = @returnresult OUTPUT;
    
            SET @logmessage =
                    N'return from [esp].[crawlprojectjob_preparebacklog_d1location]. '
                    + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                    + N',projectid=' + CAST(@projectid AS NVARCHAR(20))
                    + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                    + N', returnresult=' + ISNULL(@returnresult,'') 
                    ;
             EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

        IF @spreturn < 0
            THROW 50001, 'Step failed: opentext.crawlprojectjob_preparebacklog_d1location', 1;

        ----------------------------------------------------------------
        -- Step 6:  insert to backlog table
        ----------------------------------------------------------------
        EXEC @spreturn =
            [esp].[crawlprojectjob_preparebacklog_initilization_insertbacklog]
                @crawlprojectjob_id = @crawlprojectjob_id,
                @sourcelocation = @sourcelocation,
                @returnresult = @returnresult OUTPUT;

            SET @rowcount = @spreturn;
            SET @logmessage =
            N'return from [esp].[crawlprojectjob_preparebacklog_initilization_insert]. '
            + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
            + N',projectid=' + CAST(@projectid AS NVARCHAR(20))
            + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
            + N', returnresult=' + ISNULL(@returnresult,'') 
            ;
          EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

        ----------------------------------------------------------------
        -- Step 7: clear staging 
        ----------------------------------------------------------------

        EXEC @spreturn =
            [esp].[crawlprojectjob_preparebacklog_clearstaging]
                @crawlprojectjob_id = @crawlprojectjob_id,
				@agentjob_id = @crawlprojectjob_id,
                @returnresult = @returnresult OUTPUT;

            SET @logmessage =
                N'return from [esp].[crawlprojectjob_preparebacklog_clearstaging]. '
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N',projectid=' + CAST(@projectid AS NVARCHAR(20))  
                + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                + N', returnresult=' + ISNULL(@returnresult,'')
                ;
          EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

        IF @spreturn < 0
            THROW 50001, 'Step failed: esp.crawlprojectjob_preparebacklog_clearstaging', 1;

        ----------------------------------------------------------------
        -- Step 7: Final return
        ----------------------------------------------------------------
        SET @returnresult =
            CASE 
                WHEN @spreturn > 0 THEN 'initialization done'
                WHEN @spreturn = 0 THEN 'No record inserted'
                ELSE 'step failed: esp.crawlprojectjob_preparebacklog_initilization_insert'
            END;

        IF @spreturn < 0
            THROW 50001, @returnresult, 1;

        SELECT
            @spreturn AS returncode,
            @returnresult AS returnresult;

        RETURN @rowcount;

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
END;

GO
