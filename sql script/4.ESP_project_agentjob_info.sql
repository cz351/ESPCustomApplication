------------------------get next activated job-----------------------------------------------------
 SELECT TOP (1) *
            FROM srp.agentjob WITH (UPDLOCK, READPAST)
            WHERE status = N'activated'
            AND (datetime_nextrun <= sysdatetime() OR datetime_nextrun IS NULL)
            ORDER BY datetimecreated ASC

----------------get current running & activated job------------------------------------------------------------------
SELECT * FROM [srp].[agentjob] where status in ('activated','running') order by id desc


declare @projectid BIGINT = 173;

--------------check distinct agentjob belows to the project --------------------------------------------------------
SELECT distinct jobname,status FROM [srp].[agentjob] where   foreign_table = 'esp.crawlprojectjob' and foreign_id in
(select id from [esp].[crawlprojectjob] where projectid = @projectid)


--------------check indexing - full crawl job belows to the project --------------------------------------------------------
SELECT * FROM [srp].[agentjob] where   foreign_table = 'esp.crawlprojectjob' and foreign_id in
(select id from [esp].[crawlprojectjob] where projectid = @projectid)
and jobname = 'index_from_sql_opentext_dtree'
order by id desc

--------------check indexing - incremental crawl job belows to the project --------------------------------------------------
SELECT * FROM [srp].[agentjob] where   foreign_table = 'esp.crawlprojectjob' and foreign_id in
(select id from [esp].[crawlprojectjob] where projectid = @projectid)
and jobname = 'index_from_sql_opentext_dtree_incremental'
order by id desc

--------------check indexing - re crawl job belows to the project --------------------------------------------------
SELECT * FROM [srp].[agentjob] where   foreign_table = 'esp.crawlprojectjob' and foreign_id in
(select id from [esp].[crawlprojectjob] where projectid = @projectid)
and jobname in ('index_from_sql_d1_failed','index_from_sql_crawl_failed')
order by id desc, jobname desc

--------------check indexing - full crawl missing item job belows to the project --------------------------------------------------
SELECT * FROM [srp].[agentjob] where   foreign_table = 'esp.crawlprojectjob' and foreign_id in
(select id from [esp].[crawlprojectjob] where projectid = @projectid)
and jobname in ('index_from_sql_crawlmissing')
order by id desc, jobname desc

--activated the full crawl missing item job---------------------------------
UPDATE [srp].[agentjob] SET status = 'activated' where id =
(
    SELECT id FROM [srp].[agentjob] where jobname = 'index_from_sql_crawlmissing' and status = 'standby' 
        and  foreign_table = 'esp.crawlprojectjob' and foreign_id =
        (select id from [esp].[crawlprojectjob] where projectid = @projectid and nature = 'index_crawlmissing')
)


--------------check all agentjob belows to the project --------------------------------------------------------
SELECT * FROM [srp].[agentjob] where   foreign_table = 'esp.crawlprojectjob' and foreign_id in
(select id from [esp].[crawlprojectjob] where projectid = @projectid)
order by jobname, id desc

--------------check agent job by job name-----------------------------
--project job related

--full crawl job
SELECT * FROM [srp].[agentjob] where jobname = 'index_from_sql_opentext_dtree' order by id desc
--incremental crawl job
SELECT * FROM [srp].[agentjob] where jobname = 'index_from_sql_opentext_dtree_incremental' order by id desc
--re-crawl - DiscoveryOne Failed
SELECT * FROM [srp].[agentjob] where jobname = 'index_from_sql_d1_failed' order by id desc
--re-crawl - Crawl Failed
SELECT * FROM [srp].[agentjob] where jobname = 'index_from_sql_crawl_failed' order by id desc
--crawl missing
SELECT * FROM [srp].[agentjob] where jobname = 'index_from_sql_crawlmissing' order by id desc
--incremental crawl - ACL
SELECT * FROM [srp].[agentjob] where jobname = 'monitortable_opentext_dauditnew' order by id desc
--project reset 
SELECT * FROM [srp].[agentjob] where jobname = 'reset_pingar_project' order by id desc

--mainteance job - archive currentchanges table
SELECT * FROM [srp].[agentjob] where jobname = 'archive_currentchanges_to_pastchanges' order by id desc

--mainteance job - archive infor log: auditlog table
SELECT * FROM [srp].[agentjob] where jobname = 'maintenance_srpcustomapplication_shortterm' order by id desc

--mainteance job - archive trace log: auditlog table
SELECT * FROM [srp].[agentjob] where jobname = 'maintenance_srpcustomapplication_longterm' order by id desc


------------------------------------------ESPCustomApplication Agent Job ----------------------------------------------------------------------------------

---monitor D1 processor & publisher ststus -------------------------------------------
SELECT * FROM [srp].[agentjob] where jobname = 'monitor_projectdb_latestingestionstatus' order by id desc

---archive  -------------------------------------------
SELECT * FROM [srp].[agentjob] where jobname = 'monitor_projectdb_latestingestionstatus_archive' order by id desc


