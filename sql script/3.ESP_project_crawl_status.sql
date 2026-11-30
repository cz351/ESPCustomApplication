---------------------------------all crawled status -------------------------------------
select distinct status from [esp].[crawlprojectjob_transactiondetail]


UPDATE esp.crawlprojectjob set foreign_index_id = 0 WHERE nature in 
(
    'index_full',
    'index_recrawl_crawlfailed',
    'index_recrawl_d1failed'
)

---------------------------------Project crawl status-------------------------------------
declare @projectid BIGINT = 173;

select distinct status from [esp].[crawlprojectjob_transactiondetail] where projectid = @projectid

--summary by document Content Extraction Status
SELECT [contentextractionstatus], count (id) as 'total' from [esp].[crawlprojectjob_transactiondetail]
where projectid = @projectid
group by [contentextractionstatus]

--summary by document d1 submission status
SELECT [status], count (id) as 'total' from [esp].[crawlprojectjob_transactiondetail]
where projectid = @projectid
group by [status] 

--summary by document duplication status
SELECT otdataid,status,[contentextractionstatus], COUNT(*) AS duplicate_count from [esp].[crawlprojectjob_transactiondetail]
where projectid = @projectid
group by otdataid,status,[contentextractionstatus]
having count (*) > 1
order by otdataid
---------------------------------Project crawl status-------------------------------------




---------------------------------Project crawl missing item status-------------------------------------

 SELECT
                bl.sourcelocation,
                bl.otdataid,
                bl.otdataname
            FROM esp.crawlprojectjob_backlog bl
     
            INNER JOIN esp.crawlprojectjob_sourcelocation psl
                ON  psl.sourcelocation = bl.sourcelocation
             INNER JOIN esp.crawlproject p
                ON p.projectid = psl.projectid
            INNER JOIN esp.crawlprojectjob pj
                ON pj.projectid = p.projectid
            LEFT JOIN esp.crawlprojectjob_transactiondetail td
                ON td.sourcelocation = bl.sourcelocation
               AND td.foreign_index_id = bl.id
            WHERE
                    pj.projectid = @projectid
                AND td.id IS NULL                        -- missing
                AND NOT EXISTS                           -- prevent reinsert loop
                (
                    SELECT 1
                    FROM esp.crawlprojectjob_backlog b2
                    WHERE b2.otdataid = bl.otdataid
                      AND b2.crawlprojectjob_id = bl.crawlprojectjob_id
                      AND b2.datetimecreated > bl.datetimecreated
                );
---------------------------------Project crawl missing item status-------------------------------------


---------------------------------Project D1 status-----------------------------------------------------
--check d1 status of all documents 
SELECT distinct [status] FROM   [LINKED_ESPCUSTOMAPPLICATION].[ESPCustomApplication].[esp].[projectjob_transactiondetail]
where projectid = @projectid 

--summary by status
SELECT status, count (id) as 'total' from [LINKED_ESPCUSTOMAPPLICATION].[ESPCustomApplication].[esp].[projectjob_transactiondetail]
where projectid = @projectid
group by [status]

--------------------------
--select duplicated nodeid
SELECT
    otdataid,
    COUNT(*) AS duplicate_count
FROM [LINKED_ESPCUSTOMAPPLICATION].[ESPCustomApplication].[esp].[projectjob_transactiondetail]
WHERE otdataid IS NOT NULL
GROUP BY otdataid
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;

---------------------------------Project D1 status-------------------------------------


---------------------------------Project re-crawl status-------------------------------------

--check all registered re-crawl 
SELECT * FROM [esp].[crawlprojectjob_backlog_recrawl] where 
sourcelocation in  
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
order by otdataid desc

--check re-crawl required - crawl_failed
SELECT * FROM [esp].[crawlprojectjob_transactiondetail] 
where projectid = @projectid and [status] in (SELECT [status] FROM [srp].[statuslist] where [nature] = 'crawl_failed' )
order by id desc

--check re-crawl has been registered - crawl_failed
SELECT * FROM [esp].[crawlprojectjob_backlog_recrawl] where 
    sourcelocation in  
        (SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
    and [status] in (SELECT [status] FROM [srp].[statuslist] where [nature] = 'crawl_failed' )
order by id desc;


--check re-crawl required - d1_failed
SELECT * FROM   [LINKED_ESPCUSTOMAPPLICATION].[ESPCustomApplication].[esp].[projectjob_transactiondetail]
where 
    projectid = @projectid 
    and [status] in (SELECT [status] FROM [srp].[statuslist] where [nature] = 'd1_failed' )

--check re-crawl has been registered - d1_failed
SELECT * FROM [esp].[crawlprojectjob_backlog_recrawl] where 
    sourcelocation in  
        (SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
    and [status] in (SELECT [status] FROM [srp].[statuslist] where [nature] = 'd1_failed' )
order by id desc;


--check duplicated otdataid on all registered re-crawl 
SELECT otdataid,status, COUNT(*) AS duplicate_count from [esp].[crawlprojectjob_backlog_recrawl]
where  
sourcelocation in  
(SELECT sourcelocation FROM [esp].[crawlprojectjob_sourcelocation] where projectid = @projectid)
group by otdataid,status
having count (*) > 1
order by otdataid

-- taxnomoy summary count 
  ;WITH DocConceptCount AS
(
    SELECT
        DocumentId,
        COUNT(ConceptId) AS ConceptCount
    FROM dbo.[Data]
    GROUP BY DocumentId
)
SELECT
    CASE
        WHEN ConceptCount < 100 THEN 'Below 100'
        WHEN ConceptCount BETWEEN 100 AND 199 THEN '100 - 199'
        WHEN ConceptCount BETWEEN 200 AND 299 THEN '200 - 299'
        WHEN ConceptCount BETWEEN 300 AND 399 THEN '300 - 399'
        WHEN ConceptCount BETWEEN 400 AND 499 THEN '400 - 499'
        ELSE '500 and Above'
    END AS ConceptCountRange,
    COUNT(*) AS DocumentCount
FROM DocConceptCount
GROUP BY
    CASE
        WHEN ConceptCount < 100 THEN 'Below 100'
        WHEN ConceptCount BETWEEN 100 AND 199 THEN '100 - 199'
        WHEN ConceptCount BETWEEN 200 AND 299 THEN '200 - 299'
        WHEN ConceptCount BETWEEN 300 AND 399 THEN '300 - 399'
        WHEN ConceptCount BETWEEN 400 AND 499 THEN '400 - 499'
        ELSE '500 and Above'
    END
ORDER BY
    MIN(ConceptCount);

