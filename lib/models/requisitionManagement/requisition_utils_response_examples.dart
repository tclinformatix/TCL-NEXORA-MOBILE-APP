// Without any query param:
const sample1 = {
  "requisition_status": {
    "DRAFT": "Draft",
    "SUBMITTED": "Submitted",
    "REJECTED": "Rejected",
    "APPROVED": "Approved",
    "RECIEVED": "Recieved",
  },
  "requisition_priority": {
    "LOW": "Low",
    "MEDIUM": "Medium",
    "HIGH": "High",
    "URGENT": "Urgent",
  },
  "companies": [
    {
      "id": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "reference_id": "1",
      "company_name": "Tanvir Constructions Limited",
    },
  ],
};

// With company_id query param:
const sample2 = {
  "requisition_status": {
    "DRAFT": "Draft",
    "SUBMITTED": "Submitted",
    "REJECTED": "Rejected",
    "APPROVED": "Approved",
    "RECIEVED": "Recieved",
  },
  "requisition_priority": {
    "LOW": "Low",
    "MEDIUM": "Medium",
    "HIGH": "High",
    "URGENT": "Urgent",
  },
  "companies": [
    {
      "id": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "reference_id": "1",
      "company_name": "Tanvir Constructions Limited",
    },
  ],
  "unit": [
    {
      "id": "80a12813-6e50-4431-a022-987d328cc0fe",
      "name": "Not Applicable - N/A",
      "symbol": "Not Applicable - N/A",
    },
    {
      "id": "e7908132-6af3-4350-85b7-0fd6c80c93f0",
      "name": "Sum",
      "symbol": "Sum",
    },
  ],
  "projects": [
    {"project_code": "PCT-887-1", "project_name": "Project create test 1"},
    {"project_code": "SHA-89E", "project_name": "Shan Build"},
  ],
  "employees": [
    {
      "employee_id": "TCLT3076",
      "employee_full_name": "farhan",
      "employee_first_name": "Kamal",
      "employee_last_name": "Hossain",
      "company_name": "Tanvir Constructions Limited",
      "employee_department_name": "None",
      "employee_designation_title": "None",
    },
    {
      "employee_id": "TCLT2687",
      "employee_full_name": "farhan",
      "employee_first_name": "Rezwan",
      "employee_last_name": "Anik",
      "company_name": "Tanvir Constructions Limited",
      "employee_department_name": "None",
      "employee_designation_title": "None",
    },
  ],
};

// With company_id and project_code query param:
const sample3 = {
  "requisition_status": {
    "DRAFT": "Draft",
    "SUBMITTED": "Submitted",
    "REJECTED": "Rejected",
    "APPROVED": "Approved",
    "RECIEVED": "Recieved",
  },
  "requisition_priority": {
    "LOW": "Low",
    "MEDIUM": "Medium",
    "HIGH": "High",
    "URGENT": "Urgent",
  },
  "companies": [
    {
      "id": "9dbef4fc-f248-4a40-bfe6-a1454436b893",
      "reference_id": "1",
      "company_name": "Tanvir Constructions Limited",
    },
  ],
  "unit": [
    {
      "id": "80a12813-6e50-4431-a022-987d328cc0fe",
      "name": "Not Applicable - N/A",
      "symbol": "Not Applicable - N/A",
    },
    {
      "id": "e7908132-6af3-4350-85b7-0fd6c80c93f0",
      "name": "Sum",
      "symbol": "Sum",
    },
  ],
  "projects": [
    {"project_code": "PCT-887-1", "project_name": "Project create test 1"},
    {"project_code": "SHA-89E", "project_name": "Shan Build"},
  ],
  "employees": [
    {
      "employee_id": "TCLT3076",
      "employee_full_name": "farhan",
      "employee_first_name": "Kamal",
      "employee_last_name": "Hossain",
      "company_name": "Tanvir Constructions Limited",
      "employee_department_name": "None",
      "employee_designation_title": "None",
    },
    {
      "employee_id": "TCLT2687",
      "employee_full_name": "farhan",
      "employee_first_name": "Rezwan",
      "employee_last_name": "Anik",
      "company_name": "Tanvir Constructions Limited",
      "employee_department_name": "None",
      "employee_designation_title": "None",
    },
  ],
  "cost_center": [
    {
      "id": "ce76a6f6-582c-4bf4-b421-5980cb493d09",
      "cost_center_name": "Xerxes Hays",
    },
  ],

  "warehouse": [
    {
      "id": "6e8a0ec1-4095-4710-9444-bc46a72d40cf",
      "code": "WH-002",
      "name": "123",
    },
    {
      "id": "68059478-e4e7-4052-957e-24257701a018",
      "code": "WH-004",
      "name": "1234",
    },
  ],
};
