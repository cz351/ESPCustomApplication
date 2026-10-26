USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [esp].[crawlprojectjob_querybacklog_recrawl]
(
    @crawlprojectjob_id BIGINT,
    @foreign_index_id   BIGINT,
    @returnresult       NVARCHAR(200) = NULL OUTPUT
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

    ------------------------------------------------------------
    -- Messages
    ------------------------------------------------------------
    DECLARE @Message_invalidJobId NVARCHAR(50) =
        N'Invalid jobId. jobId must be greater than 0.';

    DECLARE @Message_projectisresetting NVARCHAR(200) =
        N'Invalid project status. project is resetting, wait for resetting job to finish.';

    DECLARE @Message_invalidIndexId NVARCHAR(50) =
        N'Invalid foreign_index_id. cannot be null or negative.';

    DECLARE @Message_jobDoesNotExist NVARCHAR(50) =
        N'No crawljob record found for the given job id: ';

    DECLARE @Message_successful NVARCHAR(50) =
        N'backlog retrieved successfully';


    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
    DECLARE
        @spreturn     INT,
        @projectid    BIGINT,
        @projectstatus NVARCHAR(50),
        @logmessage NVARCHAR(4000),
        @rowcount     INT = 0,
        @loglevel_current INT
        ;
    ------------------------------------------------------------
    -- Input validation
    ------------------------------------------------------------
    IF @crawlprojectjob_id IS NULL OR @crawlprojectjob_id <= 0
    BEGIN
        SET @returnresult = @Message_invalidJobId;
        RETURN -1;
    END;

    IF @foreign_index_id IS NULL OR @foreign_index_id < 0
    BEGIN
        SET @returnresult = @Message_invalidIndexId;
        RETURN -1;
    END;

    ------------------------------------------------------------
    -- Resolve project WITH (UPDLOCK, HOLDLOCK)
    ------------------------------------------------------------
    SELECT 
        @projectid = j.[projectid],
        @projectstatus = b.[status]
    FROM esp.crawlprojectjob j
        INNER JOIN esp.crawlproject b ON
        j.projectid = b.projectid   
    WHERE j.id = @crawlprojectjob_id;

    SET @rowcount = @@ROWCOUNT;
 
    SET @logmessage = CONCAT(
            '@crawlprojectjob_id:', @crawlprojectjob_id,
            ', @foreign_index_id:', @foreign_index_id,
             ', status:', @projectstatus,
            ', rowcount:', @rowcount
        );

        EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

    IF @projectid IS NULL
    BEGIN
        SET @returnresult = @Message_jobDoesNotExist + CAST(@crawlprojectjob_id AS NVARCHAR(20));
        RETURN -1;
    END;

    ------------------------------------------------------------
    -- Check project status
    ------------------------------------------------------------
    IF @projectstatus = 'resetting'
    BEGIN
        SET @returnresult = @Message_projectisresetting;
        RETURN -1;
    END;
    ------------------------------------------------------------
    -- Main logic
    ------------------------------------------------------------
    BEGIN TRY
    --SELECT @loglevel_current = ISNULL([value], 1) FROM [srp].[Configuration] WHERE [key] = 'CFG_SRP_SQL_LogLevel';
        SELECT @loglevel_current = COALESCE(TRY_CAST([value] AS INT), 1) FROM srp.Configuration WHERE [key] = 'CFG_SRP_SQL_LogLevel';

        IF @loglevel_current >= @level_trace
        BEGIN
            DECLARE @transdata TABLE
            (
                sourcelocation BIGINT,
                otdataid BIGINT,
                otsubtype INT,
                otdataname NVARCHAR(255),
                otversion INT,
                otancestor NVARCHAR(MAX),
                otfilelength BIGINT,
                otdatetimecreated DATETIME2,
                datetimecreated DATETIME2,
                parentid BIGINT,
                id BIGINT
            );
                     
            INSERT INTO @transdata
            EXEC @spreturn =
                esp.crawlprojectjob_querybacklog_recrawl_impt
                        @crawlprojectjob_id = @crawlprojectjob_id,
                        @foreign_index_id   = @foreign_index_id,
                        @returnresult       = @returnresult OUTPUT;


                 SET @logmessage = CONCAT(
                    'return from esp.crawlprojectjob_querybacklog_recrawl_impt.',
                    ',@spreturn:', @spreturn,
                     ',@returnresult:',@returnresult
                    );
                EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc, @message = @logmessage;

            DECLARE @jsontransdata NVARCHAR(MAX);

            SELECT @jsontransdata =
            (
                SELECT 
                    @crawlprojectjob_id as 'crawlprojectjob_id' ,
                    @foreign_index_id as 'foreign_index_id',
                    sourcelocation,
                    otdataid
                FROM @transdata
                FOR JSON PATH
            );

            IF @jsontransdata IS NOT NULL
                EXEC srp.trans_insertlog @procname = @proc,  @data     = @jsontransdata;

            SELECT * FROM @transdata;
            SET @rowcount = @@ROWCOUNT;
            RETURN @rowcount;
        END
        ELSE
        BEGIN
            EXEC @spreturn =
                esp.crawlprojectjob_querybacklog_recrawl_impt
                @crawlprojectjob_id = @crawlprojectjob_id,
                @foreign_index_id   = @foreign_index_id,
                @returnresult       = @returnresult OUTPUT;
 
                SET @logmessage = CONCAT(
                'return from esp.crawlprojectjob_querybacklog_recrawl_impt.',
                ',@spreturn:', @spreturn,
                ',@returnresult:',@returnresult
                );

                EXEC srp.audit_insertlog
                @loglevel = @level_info,
                @procname = @proc,
                @message = @logmessage;

            RETURN @spreturn;
        END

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
    END CATCH
END;

GO
