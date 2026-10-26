USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [srp].[agentjobtemplate](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[jobname] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[script] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[scheduletype] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[occurs_in_every_minutes] [int] NULL,
	[effective_start_date] [datetime] NULL,
	[triggertype] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[datetimecreated] [datetime2](7) NULL,
	[datetimelastupdated] [datetime2](7) NULL,
	[status_on_created] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status_on_created_recurring] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_agentjobtemplate] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_agentjobtemplate_trigger_auto] ON [srp].[agentjobtemplate]
(
	[triggertype] ASC,
	[status] ASC,
	[effective_start_date] ASC,
	[id] ASC
)
INCLUDE([jobname],[script],[occurs_in_every_minutes]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [srp].[agentjobtemplate] ADD  CONSTRAINT [DF_agentjobtemplate_scheduletype]  DEFAULT (N'onetime') FOR [scheduletype]
GO
ALTER TABLE [srp].[agentjobtemplate] ADD  CONSTRAINT [DF_agentjobtemplate_occurs_in_every_minutes]  DEFAULT ((0)) FOR [occurs_in_every_minutes]
GO
ALTER TABLE [srp].[agentjobtemplate] ADD  CONSTRAINT [DF_agentjobtemplate_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
