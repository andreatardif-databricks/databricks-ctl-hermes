import json
from typing import Any, List, Optional

from langchain.schema import OutputParserException
from langchain_core.output_parsers import JsonOutputParser
from langchain_core.output_parsers.format_instructions import JSON_FORMAT_INSTRUCTIONS
from langchain_core.outputs import Generation
from pydantic import BaseModel, Field

from bl_message_monitoring.config import LABEL_COLS


class CustomJsonOutputParser(JsonOutputParser):
    """
    A custom JSON output parser that extends the base JsonOutputParser.

    This parser allows for more refined control over parsing specific items
    from a JSON output, with the ability to specify which items should be
    included in the final parsed result.

    Attributes:
        parse_items (List[str]): A list of specific keys to parse from the JSON output.
    """

    parse_items: List[str] = ["SA_Buffers", "SA_Capability", "SA_Desire", "SA_Intent"]

    def get_format_instructions(self) -> str:
        """
        Generate formatted JSON parsing instructions with a reduced schema.

        This method customizes the JSON schema by:
        - Removing extraneous fields like 'title' and 'type'
        - Filtering properties to include only specified parse_items
        - Ensuring the parsed output includes only the required fields

        Returns:
            str: Formatted JSON parsing instructions
        """
        if self.pydantic_object is None:
            return "Return a JSON object."
        else:
            # Copy schema to avoid altering original Pydantic schema.
            schema = dict(self._get_schema(self.pydantic_object).items())

            # Remove extraneous fields.
            reduced_schema = schema
            if "title" in reduced_schema:
                del reduced_schema["title"]
            if "type" in reduced_schema:
                del reduced_schema["type"]

            reduced_schema["properties"] = {
                k: v
                for k, v in reduced_schema["properties"].items()
                if k in self.parse_items
            }
            reduced_schema["required"] = self.parse_items
            # Ensure json in context is well-formed with double quotes.
            schema_str = json.dumps(reduced_schema, ensure_ascii=False)
            return JSON_FORMAT_INSTRUCTIONS.format(schema=schema_str)

    def parse(self, text: str) -> Any:
        """Parse the output of an LLM call to a JSON object.

        Args:
            text: The output of the LLM call.

        Returns:
            The parsed JSON object.
        """
        try:
            return self.parse_result([Generation(text=text)])
        except OutputParserException:
            return {k: False for k in self.parse_items}


class SupPhaseOutput(BaseModel):
    """
    A Pydantic model representing the output of a Suicide Prevention (SP) phase analysis.

    This model captures various aspects of suicide risk assessment and support,
    including immediate risk assessment, suicide-related attributes,
    and support-related factors.

    Attributes:
        IRA_SelfHarm (Optional[bool]): Indicates immediate risk of self-harm.
        IRA_Thoughts (Optional[bool]): Indicates presence of suicide thoughts.
        SA_Buffers (bool): Identifies strengths and resilience factors.
        SA_Capability (bool): Assesses capability for self-harm or suicide.
        SA_Desire (bool): Evaluates desire to end life.
        SA_Intent (bool): Measures intent to act on suicide thoughts.
        SP_copingSkills (Optional[bool]): Presence of coping skills discussion.
        SP_resources (Optional[bool]): Indication of resources shared.
        SP_socialSupport (Optional[bool]): Presence of social support discussion.
    """

    IRA_SelfHarm: Optional[bool] = Field(
        description="""Refers to assessing immediate safety discussion, specifically about self-harm. Including but not limited to the following question:
    - Have you taken any action to harm yourself today?"""
    )
    IRA_Thoughts: Optional[bool] = Field(
        description="""Refers to assessing immediate safety discussion, specifically about suicide thoughts. Including but not limited to the following question:
    - Have you had any thoughts of suicide in the last few days, including today?"""
    )
    SA_Buffers: bool = Field(
        description="""Refer to the areas of strength and resilience that can help mitigate a texter's risk of suicide. Including but not limited to:
    - indecision about ending their life
    - reasons for living
    - immediate support
    - sense of purpose
    - planning for the future
    - social supports
    - core beliefs
    - willingness to collaborate on methods for staying safe"""
    )
    SA_Capability: bool = Field(
        description="""Refers to the ability to cause lethal harm to themselves, including but not limited to:
    - suicide attempts
    - history of self-harm
    - emotional dysregulation
    - current intoxication
    - available means
    - substance abuse
    - exposure to someone else's suicide
    - sleep disturbance
    - increased anxiety
    - history of violence to others"""
    )
    SA_Desire: bool = Field(
        description="""Refers to when a texter wants to end their life. Including but not limited to:
    - suicide ideation
    - feelings of intense hopelessness
    - isolation
    - perceived burden
    - feeling trapped
    - self-hate
    - psychological pain
    - feeling intolerably alone"""
    )
    SA_Intent: bool = Field(
        description="""Refers to the extent to which the texter intends to act on their thoughts of suicide. Including but not limited to:
    - expression of intent to die
    - plan or method to die known
    - timeframe to die known
    - in progress attempt
    - ongoing self-harm
    - suicide preparatory behaviors."""
    )
    SP_copingSkills: Optional[bool] = Field(
        description="Refers to discussion of coping skills which are internal and refer to anything that the texter can do on their own to help empower them and instill hope."
    )
    SP_resources: Optional[bool] = Field(
        description="Refers to discussion of sharing online resources."
    )
    SP_socialSupport: Optional[bool] = Field(
        description="Refers to discussion of social support which are often external as they often involve people, places, or activities that can help provide comfort from heightened emotions."
    )


# Create a parser instance with the SupPhaseOutput model and specified label columns
parser = CustomJsonOutputParser(pydantic_object=SupPhaseOutput, parse_items=LABEL_COLS)
