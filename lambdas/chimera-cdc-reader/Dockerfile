FROM public.ecr.aws/lambda/python:3.12

# Install system dependencies for psycopg2
RUN dnf install -y postgresql15-devel gcc python3-devel && \
    dnf clean all

# Install Python dependencies
RUN pip install --no-cache-dir psycopg2-binary boto3

# Copy function code
COPY app.py ${LAMBDA_TASK_ROOT}

# Set the CMD to your handler
CMD [ "app.lambda_handler" ]
