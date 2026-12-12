# Docker setup

TestGenerator provides functionality to push a set of test patients to a
SQL Server (MSSQL), PostgreSQL, Databricks or DuckDB (default) database.

For PostgreSQL and MSSQL, one of the fastest ways to create a temporary
and isolated database is to use a Docker container.

After setting up the container(s), we recommend using the extensions in
Positron (or VS Code) to manage the databases (see instructions below).

## Windows

The easiest way to run the Docker engine on Windows is by using Docker
Desktop.

#### Install and Start Docker Desktop

If you do not already have Docker Desktop installed, you can install it
using winget. Open PowerShell and run:

``` bash
winget install -e --id Docker.DockerDesktop
```

After installation, open Docker Desktop and wait until the Docker engine
is running.

#### PostgreSQL container

Once Docker Desktop is running in the background, run this exact command
in PowerShell. It sets the user and admin password, creates the
database, opens the required port, and runs the container in the
background:

``` bash
docker run --name postgres_test -e POSTGRES_USER=admin -e POSTGRES_PASSWORD='TestPass123!' -e POSTGRES_DB=cdm -p 5432:5432 -d postgres:latest
```

#### Load your test data!

That’s it! You now have a local PostgreSQL server actively running with
the cdm database initialized.

You can return to your R session and load your patients with
TestGenerator. The package will connect to localhost:5432 using the
credentials defined above, which you need to set up as environment
variables, either manually as shown or permanently with
[`usethis::edit_r_environ()`](https://usethis.r-lib.org/reference/edit.html).

``` r


Sys.setenv(POSTGRESQL_SERVER = "localhost")
Sys.setenv(POSTGRESQL_DBNAME = "cdm")
Sys.setenv(POSTGRESQL_PORT = 5432)
Sys.setenv(POSTGRESQL_USER = "admin")
Sys.setenv(POSTGRESQL_PASSWORD = "TestPass123!")

cdm <- TestGenerator::patientsCDM(
  testName = "pregnancy",
  cdmVersion = "5.4",
  dbms = "postgresql"
)
```

Cleanup: When you are done developing for the day, you can pause the
container by running `docker stop postgres_test` in PowerShell.

### MSSQL Container

To create an MSSQL server in a Docker container, the process is very
similar. Once Docker Desktop is running in the background, start the
official SQL Server 2022 image.

Run this exact command in PowerShell. It accepts the user agreement,
sets the admin password, opens the required port, and runs the container
in the background:

``` bash

docker run -e "ACCEPT_EULA=Y" -e "MSSQL_SA_PASSWORD=YourStrong@Pass123" -p 1433:1433 --name test-sqlserver -d mcr.microsoft.com/mssql/server:2022-latest
```

#### Create the Test Database

Now that the server is running, we need to create the specific database
named cdm that the R package tests expect to connect to.

Run this command to execute the database creation query directly inside
your running container:

``` bash
docker exec -it test-sqlserver /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "YourStrong@Pass123" -C -Q "CREATE DATABASE cdm;"
```

#### Load your test data!

``` r


Sys.setenv(SQLSERVER_SERVER="localhost")
Sys.setenv(SQLSERVER_DBNAME="cdm")
Sys.setenv(SQLSERVER_PORT=1433)
Sys.setenv(SQLSERVER_USER="sa")
Sys.setenv(SQLSERVER_PASSWORD="YourStrong@Pass123")

cdm <- TestGenerator::patientsCDM(
  testName = "pregnancy",
  cdmVersion = "5.4",
  dbms = "sqlserver"
)
```

## macOS

The easiest and most lightweight way to run the Docker engine is by
using Colima.

#### Install and Start Colima

If you do not already have Docker and Colima installed, you can easily
install Colima via Homebrew. Open your Mac Terminal and run:

``` bash
brew install colima
colima start
```

### PostgreSQL container

Once Colima is running in the background, run this exact command in your
terminal. It sets the user and admin password, creates the database,
opens the required port, and runs the container in the background:

``` bash
docker run --name postgres_test -e POSTGRES_USER=admin -e POSTGRES_PASSWORD='TestPass123!' -e POSTGRES_DB=cdm -p 5432:5432 -d postgres:latest
```

#### Load your test data!

That’s it! You now have a local PostgreSQL server actively running with
the cdm database initialized.

You can return to your R session and load your patients with
TestGenerator. The package will connect to localhost:5432 using the
credentials defined above, which you need to set up as environment
variables, either manually as shown or permanently with
[`usethis::edit_r_environ()`](https://usethis.r-lib.org/reference/edit.html).

``` r


Sys.setenv(POSTGRESQL_SERVER = "localhost")
Sys.setenv(POSTGRESQL_DBNAME = "cdm")
Sys.setenv(POSTGRESQL_PORT = 5432)
Sys.setenv(POSTGRESQL_USER = "admin")
Sys.setenv(POSTGRESQL_PASSWORD = "TestPass123!")

cdm <- TestGenerator::patientsCDM(
  testName = "pregnancy",
  cdmVersion = "5.4",
  dbms = "postgresql"
)
```

Cleanup: When you are done developing for the day, you can pause the
container by running `docker stop postgres_test` in your terminal.

### MSSQL Container

To create an MSSQL server in a Docker container, the process is very
similar. Once Colima is running in the background, start the official
SQL Server 2022 image.

Run this exact command in your terminal. It accepts the user agreement,
sets the admin password, opens the required port, and runs the container
in the background:

``` bash

docker run -e "ACCEPT_EULA=Y" -e "MSSQL_SA_PASSWORD=YourStrong@Pass123" -p 1433:1433 --name test-sqlserver -d mcr.microsoft.com/mssql/server:2022-latest
```

#### Create the Test Database

Now that the server is running, we need to create the specific database
named cdm that the R package tests expect to connect to.

Run this command to execute the database creation query directly inside
your running container:

``` bash
docker exec -it test-sqlserver /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "YourStrong@Pass123" -C -Q "CREATE DATABASE cdm;"
```

#### Load your test data!

``` r


Sys.setenv(SQLSERVER_SERVER="localhost")
Sys.setenv(SQLSERVER_DBNAME="cdm")
Sys.setenv(SQLSERVER_PORT=1433)
Sys.setenv(SQLSERVER_USER="sa")
Sys.setenv(SQLSERVER_PASSWORD="YourStrong@Pass123")

cdm <- TestGenerator::patientsCDM(
  testName = "pregnancy",
  cdmVersion = "5.4",
  dbms = "sqlserver"
)
```

## Positron extensions

#### Container tools

A fast and easy way to activate the containers is to add the [Container
Tools](https://p3m.dev/client/#/repos/openvsx/packages/ms-azuretools.vscode-containers/overview)
extension from ‘ms-azuretools’. After installing, the extension will
recognize the individual containers that you have set up on your
machine.

![Inactive PostgreSQL and MSSQL containers in the Container Tools
extension](../reference/figures/container-tools-inactive.png)

Inactive PostgreSQL and MSSQL containers in the Container Tools
extension

Right-click the container that you want to activate and click ‘Start’
from the menu.

![Active PostgreSQL and MSSQL containers in the Container Tools
extension](../reference/figures/container-tools-active.png)

Active PostgreSQL and MSSQL containers in the Container Tools extension

#### PostgreSQL and MSSQL extensions

From there, you can choose any popular PostgreSQL and/or MSSQL
extensions to activate your database. You just have to add a new
connection and enter your credentials once.

![PostgreSQL connection settings in a Positron
extension](../reference/figures/postresql-edit-connection.png)

PostgreSQL connection settings in a Positron extension

If set up correctly, you can open an MSSQL or PostgreSQL connection
whenever you need it by activating the container and the database from
the extensions. If an error is shown, try restarting Docker Desktop or
Colima first to reset the container.
