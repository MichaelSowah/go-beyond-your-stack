defmodule Pathfinder.Goals.Roles do
  @moduledoc """
  Role templates: the skills (by graph name) and levels a role typically needs.

  Names must exist in `priv/skills.json`; a test checks every template against
  the real graph.
  """

  @roles [
    %{
      key: "backend_node",
      title: "Backend developer (Node.js)",
      skills: [
        {"JavaScript", 3},
        {"TypeScript", 3},
        {"Node.js", 4},
        {"Express.js", 3},
        {"REST API", 3},
        {"PostgreSQL", 3},
        {"Docker", 2},
        {"Jest", 2},
        {"Git", 3}
      ]
    },
    %{
      key: "frontend_react",
      title: "Frontend developer (React)",
      skills: [
        {"HTML", 3},
        {"CSS", 3},
        {"JavaScript", 4},
        {"TypeScript", 3},
        {"React.js", 4},
        {"Next.js", 3},
        {"Tailwind", 2},
        {"Jest", 2}
      ]
    },
    %{
      key: "python_backend",
      title: "Backend developer (Python)",
      skills: [
        {"Python", 4},
        {"FastAPI", 3},
        {"REST API", 3},
        {"PostgreSQL", 3},
        {"Docker", 2},
        {"Git", 3}
      ]
    },
    %{
      key: "java_backend",
      title: "Backend developer (Java)",
      skills: [
        {"Java", 4},
        {"Spring Boot", 3},
        {"Microservices", 3},
        {"PostgreSQL", 3},
        {"Docker", 2},
        {"Kubernetes", 2}
      ]
    },
    %{
      key: "devops",
      title: "DevOps engineer",
      skills: [
        {"Linux", 3},
        {"Bash", 3},
        {"Docker", 4},
        {"Kubernetes", 3},
        {"Terraform", 3},
        {"AWS", 3},
        {"GitHub Actions", 3}
      ]
    },
    %{
      key: "ai_engineer",
      title: "AI engineer",
      skills: [
        {"Python", 4},
        {"AI Engineering", 3},
        {"Prompt Engineering", 3},
        {"OpenAI API", 3},
        {"RAG", 3},
        {"LangChain", 2},
        {"Docker", 2}
      ]
    },
    %{
      key: "mobile_flutter",
      title: "Mobile developer (Flutter)",
      skills: [{"Dart", 4}, {"Flutter", 4}, {"Firebase", 3}, {"REST API", 3}, {"Git", 3}]
    }
  ]

  @type role :: %{key: String.t(), title: String.t(), skills: [{String.t(), 1..5}]}

  @spec all() :: [role()]
  def all, do: @roles

  @spec fetch(String.t()) :: {:ok, role()} | {:error, {:unknown_role, String.t()}}
  def fetch(key) do
    case Enum.find(@roles, &(&1.key == key)) do
      nil -> {:error, {:unknown_role, key}}
      role -> {:ok, role}
    end
  end

  @doc "`{title, key}` pairs for select inputs."
  def options, do: Enum.map(@roles, &{&1.title, &1.key})
end
