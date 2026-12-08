#!/bin/sh
#pull the latest changes from the main branch of the repository using the provided GitHub username and password for authentication.
git reset --hard
git fetch
git pull origin main