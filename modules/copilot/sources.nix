{ obsidian-skills }:

{
  # -------------------------------------------------------------------------
  # Agents
  # Add entries as: name = "${some-input}/agents/name.agent.md";
  # -------------------------------------------------------------------------
  agents = { };

  # -------------------------------------------------------------------------
  # Skills
  # Local: reference a path relative to this file (directory with SKILL.md)
  # External: "${input}/path/to/skill-dir"
  # -------------------------------------------------------------------------
  skills = {
    # Local skills
    # powerbi-modeling = ./skills/powerbi-modeling;
    # powerbi-sql      = ./skills/powerbi-sql;

    # kepano/obsidian-skills
    defuddle         = "${obsidian-skills}/plugins/obsidian/skills/defuddle";
    json-canvas      = "${obsidian-skills}/plugins/obsidian/skills/json-canvas";
    obsidian-bases   = "${obsidian-skills}/plugins/obsidian/skills/obsidian-bases";
    obsidian-cli     = "${obsidian-skills}/plugins/obsidian/skills/obsidian-cli";
    obsidian-markdown = "${obsidian-skills}/plugins/obsidian/skills/obsidian-markdown";
  };

  # -------------------------------------------------------------------------
  # Instructions
  # Add entries as: name = "${some-input}/instructions/name.instructions.md";
  # -------------------------------------------------------------------------
  instructions = { 
    conventional-commits = ./instructions/conventional-commits.instructions.md;
  };
}
