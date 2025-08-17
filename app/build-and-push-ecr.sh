#!/bin/zsh
AWS_REGION="ap-southeast-1" 
ECR_REPO_URI="058264383156.dkr.ecr.ap-southeast-1.amazonaws.com/ionos-repo" # Change to your ECR repo URI
IMAGE_NAME="backend" 
IMAGE_TAG="latest" 
DOCKERFILE_PATH="./Dockerfile"
DOCKER_CONTEXT="."

aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $ECR_REPO_URI

# Build for ARM64 platform (required for Graviton processors)
docker build --platform linux/arm64 -t $IMAGE_NAME:$IMAGE_TAG -f $DOCKERFILE_PATH $DOCKER_CONTEXT

docker tag $IMAGE_NAME:$IMAGE_TAG $ECR_REPO_URI:$IMAGE_TAG
docker push $ECR_REPO_URI:$IMAGE_TAG

