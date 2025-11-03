#!/bin/bash

# Set variables
DB_NAME=wordpress
DB_USER=wordpress
DB_PASSWORD=my-secret-pw
DB_ROOT_PASSWORD=my-secret-pw
WP_PORT=8080
MYSQL_CONTAINER_NAME=wordpress_mysql
WORDPRESS_CONTAINER_NAME=wordpress_wp
GIT_REPO_URL=https://github.com/TaliMichaeli/WordPressProject.git
BACKUP_DIR=wordpress_backup

# Function to check if a command exists
command_exists() {
  command -v "$1" &> /dev/null
}

# Function to install Docker
install_docker() {
  echo "Installing Docker..."
  sudo apt-get update
  sudo apt-get install -y apt-transport-https ca-certificates curl software-properties-common
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo apt-key add -
  sudo add-apt-repository "deb [arch=amd64] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable"
  sudo apt-get update
  sudo apt-get install -y docker-ce
}

# Function to install Docker Compose
install_docker_compose() {
  echo "Installing Docker Compose..."
  sudo curl -L "https://github.com/docker/compose/releases/download/1.29.2/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
  sudo chmod +x /usr/local/bin/docker-compose
}

# Function to install MySQL client
install_mysql_client() {
  echo "Installing MySQL client..."
  sudo apt-get update
  sudo apt-get install -y mysql-client
}

# Check if Docker is installed
if ! command_exists docker; then
  install_docker
fi

# Check if Docker Compose is installed
if ! command_exists docker-compose; then
  install_docker_compose
fi

# Check if MySQL client is installed
if ! command_exists mysql; then
  install_mysql_client
fi

# Create a Docker Compose file
cat <<EOF > docker-compose.yml
version: '3.1'

services:

  db:
    image: mysql:latest
    container_name: $MYSQL_CONTAINER_NAME
    volumes:
      - db_data:/var/lib/mysql
    environment:
      MYSQL_ROOT_PASSWORD: $DB_ROOT_PASSWORD
      MYSQL_DATABASE: $DB_NAME
      MYSQL_USER: $DB_USER
      MYSQL_PASSWORD: $DB_PASSWORD

  wordpress:
    image: wordpress:latest
    container_name: $WORDPRESS_CONTAINER_NAME
    volumes:
      - wordpress_data:/var/www/html
    ports:
      - "$WP_PORT:80"
    environment:
      WORDPRESS_DB_HOST: db:3306
      WORDPRESS_DB_NAME: $DB_NAME
      WORDPRESS_DB_USER: $DB_USER
      WORDPRESS_DB_PASSWORD: $DB_PASSWORD

volumes:
  db_data: {}
  wordpress_data: {}
EOF

# Start Docker containers
docker-compose up -d

# Wait for the containers to be ready
echo "Waiting for the containers to be ready..."
sleep 30

# Clone the Bitbucket repository
git clone $GIT_REPO_URL $BACKUP_DIR

# Restore the database
docker cp $BACKUP_DIR/backup.sql $MYSQL_CONTAINER_NAME:/var/lib/mysql/backup.sql
docker exec -i $MYSQL_CONTAINER_NAME bash -c "mysql -u$DB_USER -p$DB_PASSWORD $DB_NAME < /var/lib/mysql/backup.sql"

# Restore WordPress files
docker cp $BACKUP_DIR/html/. $WORDPRESS_CONTAINER_NAME:/var/www/html/

# Open the WordPress setup page in the default web browser
if command_exists xdg-open; then
  xdg-open "http://localhost:$WP_PORT"
elif command_exists open; then
  open "http://localhost:$WP_PORT"
else
  echo "WordPress is running. Open http://localhost:$WP_PORT in your web browser to complete the setup."
fi

echo "WordPress website is restored and running on http://localhost:$WP_PORT"
