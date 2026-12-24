#!/usr/bin/env bash
set -euo pipefail

sql=/opt/mssql-tools18/bin/sqlcmd
echo "Preparing database..."
"$sql" -S db -U sa -C -b -x -i /seed/setup.sql
echo "Creating application login..."
"$sql" -S db -U sa -C -b -i /seed/docker-user.sql
echo "Checking application permissions..."
SQLCMDPASSWORD="$TRACKER_PASSWORD" "$sql" -S db -U tracker_app -d OzonTrackerDemo -C -b -Q "SELECT COUNT(*) FROM dbo.Products"
echo "Database ready."
