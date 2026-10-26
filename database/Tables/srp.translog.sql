USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [srp].[translog](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[data] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[userid] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[modulename] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_translog] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [srp].[translog] ADD  CONSTRAINT [DF_translog_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
