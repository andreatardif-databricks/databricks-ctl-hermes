# MHI Data Export Lambda - Python with Parquet support
# DATA-1732: MHI Data Export Infrastructure

FROM public.ecr.aws/lambda/python:3.11

# Install dependencies
COPY requirements.txt ${LAMBDA_TASK_ROOT}/
RUN pip install --no-cache-dir -r ${LAMBDA_TASK_ROOT}/requirements.txt

# Copy handler code
COPY handler.py ${LAMBDA_TASK_ROOT}/

# Set the handler
CMD [ "handler.handler" ]
