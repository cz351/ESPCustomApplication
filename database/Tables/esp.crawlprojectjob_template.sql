USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[crawlprojectjob_template](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[runningmode] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_index_id] [bigint] NULL,
	[jobscript] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[datajobname] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[seqindex] [int] NULL,
	[runninginterval] [int] NULL,
	[datetimecreated] [datetime] NULL,
	[resetbacklogfromsourcelocation] [bit] NULL,
	[runningstatus] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[nature] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_crawlprojectjob_template] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [esp].[crawlprojectjob_template] ADD  CONSTRAINT [DF_crawlprojectjob_template_datetimecreated]  DEFAULT (getdate()) FOR [datetimecreated]
GO
ALTER TABLE [esp].[crawlprojectjob_template] ADD  CONSTRAINT [DF_crawlprojectjob_template_resetbacklogfromsourcelocation]  DEFAULT ((1)) FOR [resetbacklogfromsourcelocation]
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'index/incremental_index/pingar_reindex' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'crawlprojectjob_template', @level2type=N'COLUMN',@level2name=N'runningmode'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'foreign key linked to - crawlprojectjob_backlog.id/crawlprojectjob_backlogtransaction.foreign_index_id' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'crawlprojectjob_template', @level2type=N'COLUMN',@level2name=N'foreign_index_id'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'name of stored procedure' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'crawlprojectjob_template', @level2type=N'COLUMN',@level2name=N'jobscript'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'name of stored procedure' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'crawlprojectjob_template', @level2type=N'COLUMN',@level2name=N'datajobname'
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'acivated/de-activated/deleted' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'crawlprojectjob_template', @level2type=N'COLUMN',@level2name=N'status'
GO
