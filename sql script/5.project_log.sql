-----Check all error log--
SELECT * FROM [srp].[auditlog] where loglevel = 1

--check log by module name [store procedure name]
SELECT * FROM [srp].[auditlog] where NOT 
    (
        modulename  like '%Agent Job - Scheduled Job Runner%' 
    or  modulename  like '%Agent Job - Scheduled Job Runner%' 
   )
   and loglevel = 3
   and datetimecreated > '06/May/2026 11am'
   order by id desc


declare @projectid BIGINT = 170;

-----Check all project related log--
SELECT * FROM [srp].[auditlog]  




