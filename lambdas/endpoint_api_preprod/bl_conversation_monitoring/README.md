# Conversation Monitoring - Quick Reference

## Overview
This is lambda function which is used as business logic for Conversation Monitoring endpoint. It is called by chat UI to analyze conversations and evaluate Quality Indicators

## Quality Indicator Format
Each indicator is formatted as: `X.YZ` where:
- `X` = Phase number (1-3) or 4 for all-phase indicators
- `Y` = Major category within phase
- `Z` = Specific indicator (A, B, C, etc.)

## Phase I: Connect & Assess Immediate Safety 

### 1.3: Proper Risk Assessment Questions
- **1.3A**: Asked about thoughts of suicide within 20 messages
  - Check: IRA_Thoughts tag appears before message 20
  - Expected: True
  
- **1.3B**: Asked about self-harm within 20 messages
  - Check: IRA_SelfHarm tag appears before message 20
  - Expected: True
  
- **1.3C**: Used standard thoughts question
  - Check: Exact text match for standard script
  - Script: "have you had any thoughts of suicide in the last few days, including today?"
  - Expected: True
  
- **1.3D**: Used standard self-harm question
  - Check: Exact text match for standard script
  - Script: "have you taken any action to harm yourself today?"
  - Expected: True
  
- **1.3E**: Asked thoughts before self-harm
  - Check: IRA_Thoughts message number < IRA_SelfHarm message number
  - Expected: True
  
### Immediate Risk Assessment (IRA) Tags
- `IRA_Thoughts`: Assessment of suicidal thoughts
- `IRA_SelfHarm`: Assessment of self-harm actions

## Notes on Indicator Values

### Boolean Logic
- **True** = Quality indicator met OR no issue detected
- **False** = Quality indicator not met OR issue detected
- **null** = Not able to evaluate Quality indicator yet
