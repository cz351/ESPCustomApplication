declare @projectid BIGINT = 173;

-----Check project setup information--
SELECT * FROM [esp].[crawlproject] where projectid = @projectid;
SELECT * FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid;
SELECT * from [esp].[crawlprojectjob] where projectid = @projectid order by id desc;


-----Check project backlog information-------------------------------

--check all registered sourcelocation 
SELECT  DISTINCT sourcelocation FROM [esp].[crawlprojectjob_backlog] 

-----check backlog source nature ------------------------------------------------------------------
SELECT distinct nature FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)

-----check backlog count ------------------------------------------------------------------
SELECT  count (id) FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)

-------------------------check backlog count by nature ---------------------------------------------
SELECT  count (id) FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
and nature = 'crawlmissing'

-------------------------check backlog count by nature ---------------------------------------------
SELECT  count (id) FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
and nature = 'full'

-------------------------check backlog count by nature ---------------------------------------------
SELECT  count (id) FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
and nature = 'incremental'


-------------------------check backlog detail-------------------------------------------------------
SELECT  * FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
order by id desc

-------------------------check backlog detail by nature-------------------------------------------------------
SELECT  * FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
and nature = 'crawlmissing'
order by id desc

-------------------------check backlog detail by nature-------------------------------------------------------
SELECT  * FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
and nature = 'full'
order by id desc

-------------------------check backlog detail by nature-------------------------------------------------------
SELECT  * FROM [esp].[crawlprojectjob_backlog] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
and nature = 'incremental'
order by id desc



--check blacklist node
SELECT * FROM [esp].[blacklisted_nodes] where sourcelocation in 
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
order by id desc;

--summary by document duplication (backlog)
declare @sourcelocation BIGINT = 286025;
SELECT sourcelocation, correlation_id, otdataid, nature, COUNT(*) AS duplicate_count from [esp].[crawlprojectjob_backlog]
WHERE sourcelocation = @sourcelocation
    and correlation_id = 'D4A9E093-9610-472E-88C5-6FDAF368EF65'
group by sourcelocation, correlation_id, otdataid,nature
having count (*) > 1
order by sourcelocation, correlation_id, otdataid