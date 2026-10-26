USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[ingestionValidSolr](
	[Project] [bigint] NOT NULL,
	[NodeId] [bigint] NOT NULL,
	[StatusFail] [varchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[IngestDateTime] [datetime] NULL,
	[contentextractionstatus] [varchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [pk_ingestionValidSolr] PRIMARY KEY CLUSTERED 
(
	[Project] ASC,
	[NodeId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
