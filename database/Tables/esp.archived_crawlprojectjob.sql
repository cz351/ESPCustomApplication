USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[archived_crawlprojectjob](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[projectid] [bigint] NULL,
	[runningmode] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_index_id] [bigint] NULL,
	[nature] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[jobscript] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[datajobname] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[seqindex] [int] NULL,
	[runninginterval] [int] NULL,
	[resetbacklogfromsourcelocation] [bit] NULL,
	[crawlprojectjob_id] [bigint] NULL,
	[crawlprojectjob_datetimecreated] [datetime2](7) NULL,
	[datetimecreated] [datetime2](7) NOT NULL,
	[foreign_index_id_lastzerorowreturn] [bigint] NULL,
	[runningstatus] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_archived_crawlprojectjob] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [esp].[archived_crawlprojectjob] ADD  CONSTRAINT [DF_archived_crawlprojectjob_foreign_index_id]  DEFAULT ((0)) FOR [foreign_index_id]
GO
ALTER TABLE [esp].[archived_crawlprojectjob] ADD  CONSTRAINT [DF_archived_crawlprojectjob_status]  DEFAULT (N'de-activated') FOR [status]
GO
ALTER TABLE [esp].[archived_crawlprojectjob] ADD  CONSTRAINT [DF_archived_crawlprojectjob_resetbacklogfromsourcelocation]  DEFAULT ((1)) FOR [resetbacklogfromsourcelocation]
GO
ALTER TABLE [esp].[archived_crawlprojectjob] ADD  CONSTRAINT [DF_archived_crawlprojectjob_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'link to Pingar-Workspace-Project-id column' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'projectid'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'index/incremental_index/pingar_reindex' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'runningmode'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'foreign key linked to - crawlprojectjob_backlog.id/crawlprojectjob_backlogtransaction.foreign_index_id' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'foreign_index_id'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'sqltable/api' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'nature'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'name of stored procedure' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'jobscript'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'acivated/de-activated/deleted' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'status'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'foreign key linked to - crawlprojectjob_backlog.id/crawlprojectjob_backlogtransaction.foreign_index_id' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'archived_crawlprojectjob', @level2type=N'COLUMN',@level2name=N'foreign_index_id_lastzerorowreturn'
GO
