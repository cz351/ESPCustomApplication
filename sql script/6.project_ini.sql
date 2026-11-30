--init
--[esp].[crawlprojectjob_template]
UPDATE [esp].[crawlprojectjob_template] set datetimecreated = NULL 
UPDATE [esp].[crawlprojectjob_template] set status = 'deactivated' where nature in ('index_incremental_api','index_recrawl_d1')

--[srp].[agentjobtemplate]
UPDATE [srp].[agentjobtemplate] set datetimecreated = NULL, datetimelastupdated = NULL 
UPDATE [srp].[agentjobtemplate] set effective_start_date = '2026-06-07 01:00:00.000' WHERE jobname = 'maintenance_srpcustomapplication_shortterm'
UPDATE [srp].[agentjobtemplate] set effective_start_date = '2026-07-01 01:00:00.000' WHERE jobname = 'maintenance_srpcustomapplication_longterm'