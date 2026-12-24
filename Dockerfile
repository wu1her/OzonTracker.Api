FROM node:24-bookworm-slim AS ui
WORKDIR /ui
COPY ClientApp/package.json ClientApp/package-lock.json ./
RUN npm ci
COPY ClientApp/ ./
ENV VITE_API_URL=""
RUN npm run build

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS publish
WORKDIR /src
COPY OzonTracker.Api.csproj ./
RUN dotnet restore OzonTracker.Api.csproj
COPY . .
RUN dotnet publish OzonTracker.Api.csproj -c Release --no-restore -o /out

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=publish /out/ ./
COPY --from=ui /ui/dist/ ./wwwroot/
RUN mkdir -p /app/.local/keys && chown -R app:app /app/.local
USER app
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
ENTRYPOINT ["dotnet", "OzonTracker.Api.dll"]
