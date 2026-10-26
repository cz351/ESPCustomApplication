USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[staging_crawlprojectjob_backlog](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[session_id] [int] NOT NULL,
	[crawlprojectjob_id] [bigint] NOT NULL,
	[otdataid] [bigint] NOT NULL,
	[projectid] [bigint] NOT NULL,
	[sourcelocation] [bigint] NULL,
	[parentid] [bigint] NULL,
	[otsubtype] [int] NULL,
	[otdataname] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otversion] [int] NULL,
	[otfilelength] [bigint] NULL,
	[otdatetimecreated] [datetime2](7) NULL,
	[otdatetimelastupdated] [datetime2](7) NULL,
	[otdatastatus] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[sourcelocation_from_project] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[filelength_from_project] [bigint] NULL,
	[textlength_from_project] [bigint] NULL,
	[otdataname_from_project] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otparentid_from_project] [bigint] NULL,
	[crawlprojectjob_id_from_project] [bigint] NULL,
	[foreign_index_id] [bigint] NULL,
	[foreign_index_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_record_id] [bigint] NULL,
	[foreign_record_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[nature] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[audit_date] [datetime2](7) NULL,
	[audit_eventid] [bigint] NULL,
	[otlocation] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_agentjob_id] [bigint] NULL,
 CONSTRAINT [PK_staging_crawlprojectjob_backlog] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_stagingbacklog_session_id_job_id] ON [esp].[staging_crawlprojectjob_backlog]
(
	[session_id] ASC,
	[crawlprojectjob_id] ASC
)
INCLUDE([parentid],[sourcelocation],[otdataid]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[staging_crawlprojectjob_backlog] ADD  CONSTRAINT [DF_staging_crawlprojectjob_backlog_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
