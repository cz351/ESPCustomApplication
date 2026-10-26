USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[crawlprojectjob_backlog](
	[sourcelocation] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[otdataid] [bigint] NULL,
	[otsubtype] [int] NULL,
	[otdataname] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otversion] [int] NULL,
	[otancestor] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otfilelength] [bigint] NULL,
	[otdatetimecreated] [datetime] NULL,
	[otdatetimelastupdated] [datetime] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[parentid] [bigint] NOT NULL,
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[crawlprojectjob_id] [bigint] NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[nature] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_agentjob_id] [bigint] NULL,
	[correlation_id_selectbatch] [uniqueidentifier] NULL,
	[datetime_selectbatch] [datetime2](7) NULL,
	[id_selectbatch] [bigint] NULL,
	[backlog_status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_record_id] [bigint] NULL,
	[foreign_record_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otfiletype] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otmimetype] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[file_extension_from_filename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_crawlprojectjob_backlog] PRIMARY KEY NONCLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE CLUSTERED INDEX [CX_crawlprojectjob_backlog_sourcelocation_id] ON [esp].[crawlprojectjob_backlog]
(
	[sourcelocation] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_backlog_incremental] ON [esp].[crawlprojectjob_backlog]
(
	[sourcelocation] ASC,
	[otdataid] ASC,
	[otdatetimelastupdated] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_crawlprojectjob_backlog_status_id] ON [esp].[crawlprojectjob_backlog]
(
	[backlog_status] ASC,
	[id] ASC
)
INCLUDE([sourcelocation],[otdataid],[otdatetimelastupdated]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[crawlprojectjob_backlog] ADD  CONSTRAINT [DF_crawlprojectjob_backlog_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
