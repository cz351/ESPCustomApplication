USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[blacklisted_nodes](
	[sourcelocation] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otdataid] [bigint] NOT NULL,
	[otsubtype] [int] NULL,
	[otdataname] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otversion] [int] NULL,
	[otancestor] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otfilelength] [bigint] NULL,
	[ottextlength] [bigint] NULL,
	[otdatetimecreated] [datetime] NULL,
	[otdatetimelastupdated] [datetime] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[parentid] [bigint] NULL,
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[projectid] [bigint] NULL,
	[crawlprojectjob_id] [bigint] NULL,
	[blackedlisted_status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_blacklisted_nodes] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_blacklisted_nodes_otdataid_updated] ON [esp].[blacklisted_nodes]
(
	[otdataid] ASC,
	[otdatetimelastupdated] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_blacklisted_nodes_job_otdataid] ON [esp].[blacklisted_nodes]
(
	[otdataid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[blacklisted_nodes] ADD  CONSTRAINT [DF_blacklisted_nodes_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'link to Pingar-Workspace-Project-id column' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'blacklisted_nodes', @level2type=N'COLUMN',@level2name=N'projectid'
GO
