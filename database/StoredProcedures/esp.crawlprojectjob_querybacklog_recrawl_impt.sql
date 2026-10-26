USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [esp].[crawlprojectjob_querybacklog_recrawl_impt]
(
      @crawlprojectjob_id BIGINT
    , @foreign_index_id BIGINT
    , @returnresult NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN

    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    ------------------------------------------------------------
    -- Context
    ------------------------------------------------------------
    DECLARE
          @proc SYSNAME
        , @corr_id UNIQUEIDENTIFIER
        , @level_error INT = 1
        , @level_info INT = 3;

    SET @proc =
        OBJECT_SCHEMA_NAME(@@PROCID)
        + '.'
        + OBJECT_NAME(@@PROCID);

    SET @corr_id =
        COALESCE
        (
            CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),
            NEWID()
        );

    EXEC sys.sp_set_session_context
        @key = N'correlationid',
        @value = @corr_id;

    ------------------------------------------------------------
    -- Constants
    ------------------------------------------------------------
    DECLARE
          @Message_noRecords NVARCHAR(50) = N'no records found'
        , @Message_return NVARCHAR(50) = N'query done';

    DECLARE
          @runningstatus_idled NVARCHAR(50) = N'index_idled'
        , @runningstatus_running NVARCHAR(50) = N'index_running'
        , @runningstatus_finished NVARCHAR(50) = N'index_finished'
        , @crawlprojectjob_status_submitted NVARCHAR(50) = N'Submitted'
        , @backlog_status_crawling NVARCHAR(50) = N'crawling'
        ;

    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
    DECLARE
          @no_of_rows INT = 10000
        , @rowcount INT = 0
        , @service_restarted BIT = 0
    ;

    DECLARE
          @projectid BIGINT
        , @foreign_index_id_last BIGINT
        , @crawlprojectjob_runningstatus_current NVARCHAR(50)
        , @crawlprojectjob_runningstatus NVARCHAR(50)
        , @logmessage NVARCHAR(4000)
        , @spreturn INT
        , @id_crawlproject_transaction_new BIGINT;

    ------------------------------------------------------------
    -- Logging
    ------------------------------------------------------------
    SET @logmessage =
        CONCAT(
            N'procedure called',
            N', foreign_index_id=', @foreign_index_id,
            N', crawlprojectjob_id=', @crawlprojectjob_id
        );

    EXEC srp.audit_insertlog
          @loglevel = @level_info
        , @procname = @proc
        , @message = @logmessage;

    ------------------------------------------------------------
    -- Load Job
    ------------------------------------------------------------
    SELECT
          @projectid = projectid
        , @foreign_index_id_last = foreign_index_id
        , @crawlprojectjob_runningstatus_current = runningstatus
    FROM esp.crawlprojectjob
    WHERE 
        id = @crawlprojectjob_id;

    ------------------------------------------------------------
    -- Insert Transaction Record
    ------------------------------------------------------------
    DECLARE @transaction TABLE
    (
        id BIGINT PRIMARY KEY
    );

    BEGIN TRY

        INSERT INTO esp.crawlprojectjob_transaction
        (
              projectid
            , foreign_index_id
            , status
            , crawlprojectjob_id
        )
        OUTPUT inserted.id
        INTO @transaction(id)
        VALUES
        (
              @projectid
            , @foreign_index_id
            , @runningstatus_running
            , @crawlprojectjob_id
        );

        SELECT
            @id_crawlproject_transaction_new = id
        FROM @transaction
        ;

        ------------------------------------------------------------
        -- Detect Restart
        ------------------------------------------------------------
        IF @foreign_index_id = @foreign_index_id_last
           AND @crawlprojectjob_runningstatus_current <> @runningstatus_finished
           AND EXISTS
           (
               SELECT 1
               FROM esp.crawlprojectjob_transaction
               WHERE crawlprojectjob_id = @crawlprojectjob_id
                 AND foreign_index_id = @foreign_index_id
                 AND id <> @id_crawlproject_transaction_new
           )
        BEGIN
            SET @service_restarted = 1;
        END

        ------------------------------------------------------------
        -- Retrieve & Mark Batch
        ------------------------------------------------------------
        ;WITH backlog AS
        (
            SELECT TOP (@no_of_rows)
                pbb.id
            FROM esp.crawlprojectjob_backlog_recrawl pbb
            --WITH (UPDLOCK, READPAST, ROWLOCK)
            --UPDLOCK
            --race condition - prevent concurrent select the same rows
            --READPAST 
            --ignore locked rows - allow 2nd thread to move to the next available rows
            --ROWLOCK
            --tell SQL Server prefer row lock not page or table lock
            INNER JOIN esp.crawlprojectjob_sourcelocation psl
                ON pbb.sourcelocation = psl.sourcelocation
            WHERE
                    psl.projectid = @projectid
            
              --service restarted
                -- service restarted will not subject @foreign_index_id queue, it will restart from whatever missing
			    -- pbb.backlog_status IS NULL or pbb.backlog_status = 'crawling'
			--service continue
                -- continue from @foreign_index_id
			    -- pbb.backlog_status IS NULL AND pbb.id > @foreign_index_id
			AND
				(
					(
						@service_restarted = 0
						AND pbb.backlog_status IS NULL
						AND pbb.id > @foreign_index_id
					)
					OR
					--detect restart
					(
						@service_restarted = 1 
						AND
						(
							pbb.backlog_status IS NULL
							OR pbb.backlog_status = @backlog_status_crawling
						)
                          --due to crawler has index check which need to remove after #160 fix deployed
                        AND pbb.id > @foreign_index_id
					)
				)
                ----------------------------------------------------
                -- Blacklist Filter
                ----------------------------------------------------
                AND NOT EXISTS
                (
                    SELECT 1
                    FROM esp.blacklisted_nodes bn
                    WHERE bn.otdataid = pbb.otdataid
                      AND pbb.otdatetimelastupdated <= bn.otdatetimelastupdated
                )
            ORDER BY pbb.id ASC
        )

        UPDATE pbb
        SET
              backlog_status = 'crawling'  
            , id_selectbatch = @id_crawlproject_transaction_new
            , correlation_id_selectbatch = @corr_id
            , datetime_selectbatch = SYSDATETIME()

        OUTPUT
              inserted.sourcelocation
            , inserted.otdataid
            , inserted.otsubtype
            , inserted.otdataname
            , inserted.otversion
            , inserted.otancestor
            , inserted.otfilelength
            , inserted.otdatetimecreated
            , inserted.datetimecreated
            , inserted.parentid
            , inserted.id

        FROM esp.crawlprojectjob_backlog_recrawl pbb
        INNER JOIN backlog b
            ON b.id = pbb.id
            ;

        SET @rowcount = @@ROWCOUNT;
        ------------------------------------------------------------
        -- Status
        ------------------------------------------------------------
        SET @crawlprojectjob_runningstatus =
            CASE
                WHEN @rowcount = 0 AND @crawlprojectjob_runningstatus_current = @runningstatus_running THEN @runningstatus_finished
                WHEN @rowcount = 0 AND @crawlprojectjob_runningstatus_current = @runningstatus_finished THEN @runningstatus_finished
                WHEN @rowcount = 0 AND @crawlprojectjob_runningstatus_current IS NULL THEN @runningstatus_idled
                ELSE @runningstatus_running
            END
            ;

        ------------------------------------------------------------
        -- Update Job
        ------------------------------------------------------------
        UPDATE esp.crawlprojectjob
        SET
              datetimelastupdated = sysdatetime()
            , foreign_index_id = @foreign_index_id
            , runningstatus = @crawlprojectjob_runningstatus
        WHERE id = @crawlprojectjob_id;

    ------------------------------------------------------------
    -- Logging
    ------------------------------------------------------------
    SET @logmessage =
        CONCAT(
            N'update backlog and return.',
            N', projectid=', @projectid,
            N', crawlprojectjob_id=', @crawlprojectjob_id,
            N', foreign_index_id=', @foreign_index_id,
            N', foreign_index_id_last=', @foreign_index_id_last,
            N', service_restarted=', @service_restarted,
            N', id_crawlproject_transaction_new=', @id_crawlproject_transaction_new,
            N', crawlproject_status (prevous) =', @crawlprojectjob_runningstatus_current,
            N', crawlproject_status (updated)=', @crawlprojectjob_runningstatus,
            N', rowcount=', @rowcount
        );

    EXEC srp.audit_insertlog
          @loglevel = @level_info
        , @procname = @proc
        , @message = @logmessage;

        ------------------------------------------------------------
        -- Return Message
        ------------------------------------------------------------
        SET @returnresult =
            CASE
                WHEN @rowcount = 0 THEN @Message_noRecords
                ELSE @Message_return
            END;

        RETURN @rowcount;

    END TRY

    BEGIN CATCH

        DECLARE @errormessage NVARCHAR(4000);

        SET @errormessage =
            CONCAT
            (
                'error_message=', ERROR_MESSAGE(),
                ' | error_number=', ERROR_NUMBER(),
                ' | error_line=', ERROR_LINE(),
                ' | error_proc=', ISNULL(ERROR_PROCEDURE(), @proc)
            );

        EXEC @spreturn = srp.audit_insertlog
              @loglevel = @level_error
            , @procname = @proc
            , @message = @errormessage;

        RETURN (@spreturn * -1);

    END CATCH

END

GO
