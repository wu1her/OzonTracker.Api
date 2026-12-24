-- Только для изолированной демобазы Docker. Пароль подставляет sqlcmd.
USE [master];
GO
IF SUSER_ID(N'tracker_app') IS NULL
    CREATE LOGIN tracker_app WITH PASSWORD = '$(TRACKER_PASSWORD)', DEFAULT_DATABASE = OzonTrackerDemo;
GO
USE [OzonTrackerDemo];
GO
IF USER_ID(N'tracker_app') IS NULL
    CREATE USER tracker_app FOR LOGIN tracker_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO tracker_app;
GO
