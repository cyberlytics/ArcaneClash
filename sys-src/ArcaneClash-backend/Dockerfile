# Python image
FROM python:3.11-slim

# Set working directory
WORKDIR /ArcaneClash-backend

# Install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy code
COPY . .

# Expose port FastAPI runs on
EXPOSE 8000

# Run FastAPI server with uvicorn
CMD ["uvicorn", "src.main:app", "--host", "0.0.0.0", "--port", "8000"]
