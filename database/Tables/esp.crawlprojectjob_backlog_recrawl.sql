USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[crawlprojectjob_backlog_recrawl](
	[sourcelocation] [bigint] NOT NULL,
	[otdataid] [bigint] NOT NULL,
	[otsubtype] [int] NULL,
	[otdataname] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otversion] [int] NULL,
	[otancestor] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otfilelength] [bigint] NULL,
	[otdatetimecreated] [datetime] NULL,
	[otdatetimelastupdated] [datetime] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[parentid] [bigint] NULL,
	[sourcelocation_from_project] [nvarchar](4000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[filelength_from_project] [bigint] NULL,
	[textlength_from_project] [bigint] NULL,
	[otparentid_from_project] [bigint] NULL,
	[otdataname_from_project] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otdatastatus] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[foreign_index_id] [bigint] NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[crawlprojectjob_id_from_project] [bigint] NULL,
	[crawlprojectjob_id] [bigint] NULL,
	[foreign_index_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_record_id] [bigint] NULL,
	[foreign_record_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[projectid] [bigint] NULL,
	[foreign_agentjob_id] [bigint] NULL,
	[correlation_id_selectbatch] [uniqueidentifier] NULL,
	[datetime_selectbatch] [datetime2](7) NULL,
	[id_selectbatch] [bigint] NULL,
	[backlog_status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[nature] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_crawlprojectjob_backlog_recrawl] PRIMARY KEY NONCLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
CREATE CLUSTERED INDEX [CX_backlog_recrawl_sourcelocation_id] ON [esp].[crawlprojectjob_backlog_recrawl]
(
	[sourcelocation] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_backlog_recrawl_correlation] ON [esp].[crawlprojectjob_backlog_recrawl]
(
	[correlation_id] ASC
)
INCLUDE([foreign_index_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_backlog_recrawl_otdataid_lastupdated] ON [esp].[crawlprojectjob_backlog_recrawl]
(
	[otdataid] ASC,
	[otdatetimelastupdated] ASC
)
INCLUDE([id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_crawlprojectjob_backlog_recrawl_backlogstatus_id] ON [esp].[crawlprojectjob_backlog_recrawl]
(
	[backlog_status] ASC,
	[id] ASC
)
INCLUDE([sourcelocation],[otdataid],[otdatetimelastupdated]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[crawlprojectjob_backlog_recrawl] ADD  CONSTRAINT [DF_crawlprojectjob_backlog_recrawl_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
