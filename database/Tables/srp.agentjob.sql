USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [srp].[agentjob](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[jobname] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[scriptreturncode] [int] NULL,
	[scriptreturnresult] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[datetimecreated] [datetime] NULL,
	[datetimelastupdated] [datetime] NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[datetime_nextrun] [datetime] NULL,
	[foreign_id] [bigint] NULL,
	[script] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[createdfrom] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_table] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[datetime_actualrun] [datetime2](7) NULL,
	[remark] [nvarchar](4000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_agentjob_1] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_agentjob_uq_foreignid_jobname_datetimenextrun] ON [srp].[agentjob]
(
	[foreign_id] ASC,
	[jobname] ASC,
	[datetime_nextrun] ASC
)
WHERE ([status]='activated')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [srp].[agentjob] ADD  CONSTRAINT [DF_AgentJob_datetimecreated1]  DEFAULT (getdate()) FOR [datetimecreated]
GO
