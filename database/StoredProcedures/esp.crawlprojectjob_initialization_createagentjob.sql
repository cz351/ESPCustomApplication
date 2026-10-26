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

Caller:
    esp.crawlprojectjob_initialization

Purpose:
    Creates SQL Agent job entries in [srp].[agentjob] for the initialized
    crawl project jobs.

Notes:
    - Inserts rows into [srp].[agentjob] to trigger SQL Agent execution
*/

CREATE PROCEDURE [esp].[crawlprojectjob_initialization_createagentjob]
(
    @projectid BIGINT,
    @returnresult NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN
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

    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------

    DECLARE
        @spreturn     INT,
        @logmessage NVARCHAR(4000),
        @rowcount     INT = 0,
        @id_newagentjob BIGINT
        ;

        
    DECLARE @id_agentjob TABLE
    (
        id BIGINT PRIMARY KEY
    );


    ------------------------------------------------------------
    -- Main logic
    ------------------------------------------------------------
    BEGIN TRY
        INSERT INTO srp.agentjob
        (
            foreign_id,
            jobname,
            script,
            status,
            datetime_nextrun,
            createdfrom,
            foreign_table
        )
        OUTPUT inserted.id INTO @id_agentjob
        SELECT
            job.id                                    AS foreign_id,
            job.datajobname                          AS jobname,
            REPLACE(
                jobtemplate.script,
                '{crawlprojectjob_id}',
                CAST(job.id AS NVARCHAR(20))
             )                                         AS script,
             'creating'                               AS status, --jobtemplate.status_on_created,
             SYSDATETIME()                            AS datetime_nextrun,
            ----CASE
            ----    WHEN jobtemplate.scheduletype = 'recurring'
            ----        THEN DATEADD(
            ----                 MINUTE,
            ----                 jobtemplate.occurs_in_every_minutes,
            ----                 jobtemplate.effective_start_date
            ----             )
            ----    ELSE
            --        SYSDATETIME()
            --END                                       AS datetime_nextrun,
            @proc,
            'esp.crawlprojectjob'
        FROM srp.agentjobtemplate AS jobtemplate
        INNER JOIN esp.crawlprojectjob AS job
            ON jobtemplate.jobname = job.datajobname
        WHERE 
            job.projectid = @projectid
        AND jobtemplate.triggertype = 'project' 
		AND jobtemplate.status = 'activated'
        ;

        SET @rowcount = @@ROWCOUNT;
        --retrieve back the job and update 
        -- script - latest job.id 
        -- status 
        UPDATE 
         job
        SET
            job.script = REPLACE(
                        job.script,
                        '{agentjob_id}',
                        CAST(job.id AS NVARCHAR(20))
            ),
            status = jobtemplate.status_on_created
         FROM
            srp.agentjob job
         INNER JOIN @id_agentjob AS ids
            ON ids.id = job.id
         INNER JOIN srp.agentjobtemplate AS jobtemplate
            ON jobtemplate.jobname = job.jobname
         --WHERE
            --job.id IN
            --( SELECT id FROM @id_agentjob ) AND
          --job.script LIKE '%{agentjob_id}%'
         ;   

        
        SET @returnresult = 'agentjob creation done';

 
            SET @logmessage = CONCAT(
                @returnresult,
                ',@projectid:',CAST(@projectid AS NVARCHAR(10)),
                ', rowcount:',@rowcount
                );
        EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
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
        RETURN -1;
    END CATCH;
END;

GO
