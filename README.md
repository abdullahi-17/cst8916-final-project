# Rideau Canal Skateway monitoring

Abdullahi Omer | Student ID 040943215 | CST8916, Fall 2026

[Main repository](https://github.com/abdullahi-17/cst8916-final-project) · [Project links](LINKS.md) · [Azure dashboard](https://rideau-8916-ao.azurewebsites.net/)

## Scenario and objective

In this [course project](https://github.com/ramymohamed10/26F_CST8916_Final_Project_Assignment), the National Capital Commission needs to compare ice conditions along the Rideau Canal Skateway. A single average for the whole canal could hide a stretch of thin ice. The system gives each location its own safety rating and keeps a history of the readings behind it.

The [Python simulator](https://github.com/abdullahi-17/rideau-canal-sensor-simulation) sends simulated readings for Dow's Lake, Fifth Avenue and the National Arts Centre (NAC) to Azure IoT Hub every 10 seconds. The dashboard shows how ice conditions can vary along the canal. It does not report actual skating conditions.

## Architecture

![Simulated devices send readings through IoT Hub to Stream Analytics. Results go to Blob Storage and Cosmos DB. The Express app reads Cosmos DB and serves the browser.](architecture/architecture-diagram.png)

Each location has a separate device identity in `iothub-8916`. The simulator connects as `dows-lake`, `fifth-avenue` and `nac`. Each JSON message includes the location, a UTC timestamp, ice thickness, snow accumulation, surface temperature and outside air temperature.

## Stream Analytics

The job `asa-rideau-8916` reads messages from the built-in Event Hubs-compatible endpoint of `iothub-8916`. The [SQL query](stream-analytics/query.sql) uses the sensor timestamp to group readings into five-minute windows for each location. For both ice thickness and surface temperature, it calculates the average, minimum and maximum. It also records the maximum snow accumulation, average external temperature and number of readings.

The order of the safety checks matters because every set of averages that qualifies as Safe also qualifies as Caution. The query uses the five-minute averages and stops at the first match.

- Safe requires at least 30 cm of ice and a surface temperature of -2°C or colder.
- Caution requires at least 25 cm of ice and a surface temperature of 0°C or colder.
- Any other combination receives an Unsafe rating.

Stream Analytics writes each result to two Azure services in France Central.

- Cosmos DB stores one document per location and window in `RideauCanalDB/SensorAggregations`. The partition key is `/location`. The document ID combines the location and the window end time.
- Blob Storage keeps a copy as one JSON object per line in `rideau8916ao`, under `historical-data/aggregations/{date}/{time}`. The folders use the UTC date and hour.

## Web dashboard

The [dashboard](https://rideau-8916-ao.azurewebsites.net/) runs on a free F1 Linux plan in Azure App Service. The student subscription had no free App Service quota in France Central, so the web app runs in Sweden Central. The data services remain in France Central.

The [Node.js dashboard](https://github.com/abdullahi-17/rideau-canal-dashboard) uses Express to read Cosmos DB. The browser checks for updates every 30 seconds. A refresh can show the same values several times because Stream Analytics produces a new result only when a five-minute window closes.

The Express endpoint [GET /api/readings](https://rideau-8916-ao.azurewebsites.net/api/readings) returns the latest result for each location and the past hour of data. The dashboard uses the least safe rating as its overall status. If a location has no data or its reading is more than ten minutes old, the dashboard withholds the overall rating.

The simulator and Stream Analytics job were stopped after testing. The cards keep the last known values, while the charts only show readings from the past hour.

## Setup

The project uses Python 3, Node.js 22 with npm, an Azure subscription and the Azure CLI for deployment. The resources for this installation are in `cst8916-final`.

1. Register the three devices in IoT Hub. Follow the [sensor setup instructions](https://github.com/abdullahi-17/rideau-canal-sensor-simulation#installation) to install the Python dependencies and save each device connection string in the simulator's local `.env` file.
2. In the serverless Cosmos DB account `cosmos-rideau`, create `RideauCanalDB` and its `SensorAggregations` container with partition key `/location`. Create the private `historical-data` container in the storage account.
3. In Stream Analytics, connect `sensor-input` to the hub's built-in endpoint. Configure `cosmos-output` to use the Cosmos DB container and the `id` field. Set `blob-output` to the archive path above, using line-separated JSON, date format `yyyy-MM-dd` and hour format `HH`. Paste the [complete SQL query](stream-analytics/query.sql) into the job editor and save it.
4. Follow the [dashboard instructions](https://github.com/abdullahi-17/rideau-canal-dashboard#run-locally) to install dependencies and configure the Cosmos DB URI and read-only key. Keep the key on the server. For Azure, use the [App Service deployment steps](https://github.com/abdullahi-17/rideau-canal-dashboard#azure-app-service-setup).
5. Start the job, wait for Running, then run `python sensor_simulator.py` in the simulator's virtual environment. Run `npm start` in the dashboard repository. Compare the latest window at [localhost:3000](http://localhost:3000) with the stored documents after the first window closes.
6. For a full test, let the simulator run for at least 30 minutes. Check both storage outputs and capture the evidence before stopping the simulator and the metered job.

## Results and analysis

The simulator ran for just over 30 minutes on December 12, 2026. By 11:25 p.m. Ottawa time, Stream Analytics had grouped 543 readings (181 per location) into 21 results. All 21 matched across Cosmos DB and Blob Storage. The first window was partial because the simulator started about 11 seconds before the cutoff. The next six windows contained 29 or 30 readings per location.

The window ending at 11:05 p.m. in Ottawa on December 12, 2026 (04:05 UTC on December 13, 2026) included all three safety categories. The averages are rounded to two decimal places.

| Location     | Readings | Average ice thickness (cm) | Average surface temperature (°C) | Status  |
| ------------ | -------: | -------------------------: | -------------------------------: | ------- |
| Dow's Lake   |       29 |                      35.96 |                            -5.17 | Safe    |
| Fifth Avenue |       30 |                      26.82 |                            -0.93 | Caution |
| NAC          |       30 |                      19.90 |                             1.48 | Unsafe  |

Fifth Avenue averaged 26.82 cm of ice and a surface temperature just below freezing. Both values met the Caution thresholds. The ice was too thin and the surface too warm to qualify as Safe. The simulator uses a different range at each location so the same test can cover all three outcomes.

During a separate deployment test, the latest window on both the [local dashboard](screenshots/07-dashboard-local.png) and the [Azure dashboard](screenshots/08-dashboard-azure.png) changed from 11:25 p.m. to 11:35 p.m. without a manual refresh. The new window included eight readings per location. Those three new results brought the API history to 24 records, all of which matched the archive.

## Challenges and solutions

Stream Analytics failed to start because it couldn't retrieve the Event Hubs-compatible connection details from IoT Hub. Entering the hub's built-in endpoint and path directly in `sensor-input` fixed the connection. Restarting the job with the original test start time let it process the messages that had arrived during troubleshooting.

The first App Service plan request failed because the subscription allowed zero free instances in France Central. Deploying the web app in Sweden Central kept it on the free plan without moving the database.

## Video demonstration

Unlisted YouTube recording [ADD VIDEO LINK]

## AI tools used

I used CHAT GPT to review the existing Python simulator, write the Stream Analytics query and build the dashboard.

## References

- Microsoft Learn explains how to [read messages from the IoT Hub endpoint](https://learn.microsoft.com/en-us/azure/iot-hub/iot-hub-devguide-messages-read-builtin) and how [tumbling windows](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-window-functions) separate readings into fixed intervals.
- The [Cosmos DB partitioning guide](https://learn.microsoft.com/en-us/azure/cosmos-db/partitioning-overview) explains how the location key groups documents. The [App Service ZIP deployment guide](https://learn.microsoft.com/en-us/azure/app-service/deploy-zip) covers the build setting used to install dependencies during deployment.
- The [Python dependencies](https://github.com/abdullahi-17/rideau-canal-sensor-simulation/blob/main/requirements.txt) include `azure-iot-device` and `python-dotenv`. The [dashboard packages](https://github.com/abdullahi-17/rideau-canal-dashboard/blob/main/package.json) include Express, `@azure/cosmos`, Chart.js and dotenv.
