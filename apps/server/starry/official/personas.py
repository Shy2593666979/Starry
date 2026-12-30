from starry.roles import BUILTIN_ROLES
from starry.roles.community_catalog import COMMUNITY_CHARACTERS

PERSONAS = {role.code: role for role in BUILTIN_ROLES if role.code in ("girlfriend", "boyfriend")}
PERSONAS.update(
    {
        entry.character.code: entry.character
        for entry in COMMUNITY_CHARACTERS
        if entry.character.code in ("yier", "bubu")
    }
)
