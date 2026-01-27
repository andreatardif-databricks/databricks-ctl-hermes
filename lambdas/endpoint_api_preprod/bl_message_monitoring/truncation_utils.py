import logging
import re
from collections import deque
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)
from typing import Any, Dict, List, Optional

def left_trunc_tokenizer(x: str, tokenizer: Any, max_memory: int) -> str:
    """Truncate text from the left side using a tokenizer.

    Args:
        x (str): Input text to be truncated.
        tokenizer (Any): Tokenizer object capable of encoding text.
        max_memory (int): Maximum number of tokens to keep from the right side.

    Returns:
        str: Truncated text decoded from the last max_memory tokens.
    """
    return tokenizer.decode(
        tokenizer.encode(x, bos=False, eos=False)[-max_memory:]
    )

def truncate_context(
    context: str,
    x_variables: List[str],
    y: str,
    tokenizer: Any,
    max_seq_length: int = 256,
    texter_prefix: str = "\ntexter:",
    helper_prefix: str = "\nhelper:",
    truncate_to_complete_messages: bool = True,
) -> str:
    """Truncate context while maintaining token limits and optionally complete messages.

    This function intelligently truncates the context string, considering:
    - Total token count including template, input variables, and output
    - Preserving complete message structures when possible
    - Limiting the total sequence length

    Args:
        context (str): The original context string to be truncated.
        x_variables (List[str]): List of input variables/context strings.
        y (str): Output/target text.
        tokenizer (Any): Hugging Face tokenizer for encoding and decoding.
        template (str, optional): Optional template string. Defaults to "".
        max_seq_length (int, optional): Maximum sequence length in tokens. Defaults to 256.
        texter_prefix (str, optional): Prefix for texter messages. Defaults to "\ntexter:".
        helper_prefix (str, optional): Prefix for helper messages. Defaults to "\nhelper:".
        truncate_to_complete_messages (bool, optional): Whether to preserve complete message structure. Defaults to False.

    Returns:
        str: Truncated context string within token limits.
    """

    texter_prefix = left_trunc_tokenizer(
        texter_prefix, tokenizer, 0
    )  # return all tokens
    helper_prefix = left_trunc_tokenizer(
        helper_prefix, tokenizer, 0
    )  # return all tokens
    len_x = sum(
        [len(tokenizer.encode(x, bos=False, eos=False)) for x in x_variables]
    )
    len_y = len(tokenizer.encode(y, bos=False, eos=False))
    max_context = max_seq_length - len_x - len_y
    context_trunc = ""

    if max_context > 0:
        context_trunc = left_trunc_tokenizer(context, tokenizer, max_context)
        if truncate_to_complete_messages and (
            helper_prefix in context_trunc or texter_prefix in context_trunc
        ):
            # find the first prefix in the truncated context
            prefix_ = min(
                (context_trunc.find(helper_prefix), helper_prefix),
                (context_trunc.find(texter_prefix), texter_prefix),
                key=lambda x: (x[0] == -1, x[0]),
            )[1]
            if not context_trunc.startswith(prefix_):
                parts = context_trunc.split(prefix_)
                context_trunc = prefix_ + " " + prefix_.join(parts[1:])
        # if no prefix found in the truncated context, return empty context
        elif truncate_to_complete_messages:
            logging.debug(f"With max length of {max_seq_length} returned empty context")
            context_trunc = ""
    else:
        logging.debug(f"With max length of {max_seq_length} returned empty context")

    return context_trunc
