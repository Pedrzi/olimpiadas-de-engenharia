defmodule Ares.Courses do
  @moduledoc """
  The courses a visitor can pick when registering: the bachelor's and master's degrees of the
  Escola de Engenharia (UMinho), plus "Outro" for everyone else.
  """

  @other "Outro"

  @courses [
    "Licenciatura em Design e Marketing de Moda",
    "Licenciatura em Engenharia Aeroespacial",
    "Licenciatura em Engenharia Biomédica",
    "Licenciatura em Engenharia Civil",
    "Licenciatura em Engenharia de Materiais",
    "Licenciatura em Engenharia de Polímeros",
    "Licenciatura em Engenharia de Telecomunicações e Informática",
    "Licenciatura em Engenharia e Gestão de Sistemas de Informação",
    "Licenciatura em Engenharia e Gestão Industrial",
    "Licenciatura em Engenharia Eletrónica Industrial e Computadores",
    "Licenciatura em Engenharia Física",
    "Licenciatura em Engenharia Informática",
    "Licenciatura em Engenharia Mecânica",
    "Licenciatura em Engenharia Química e Biológica",
    "Licenciatura em Engenharia Têxtil",
    "Mestrado em Análise do Risco e Gestão de Infraestruturas Civis",
    "Mestrado em Análise Estrutural Avançada e Projeto com Materiais Compósitos - FRP++",
    "Mestrado em Análise Estrutural de Monumentos e Construções Históricas",
    "Mestrado em Arquitetura e Construção de Terra",
    "Mestrado em Bioinformática",
    "Mestrado em Biotecnologia",
    "Mestrado em Cibersegurança",
    "Mestrado em Cibersegurança e Ciberinteligência Internacionais",
    "Mestrado em Computação Avançada",
    "Mestrado em Construção e Reabilitação Sustentáveis",
    "Mestrado em Desafios das Cidades",
    "Mestrado em Design e Inovação de Produtos Têxteis e Acessórios",
    "Mestrado em Design para a Comunicação de Moda",
    "Mestrado em Engenharia Aeroespacial",
    "Mestrado em Engenharia Biomédica",
    "Mestrado em Engenharia Civil",
    "Mestrado em Engenharia de Estruturas",
    "Mestrado em Engenharia de Materiais",
    "Mestrado em Engenharia de Pavimentos Sustentáveis e Resilientes",
    "Mestrado em Engenharia de Polímeros",
    "Mestrado em Engenharia de Sistemas",
    "Mestrado em Engenharia de Telecomunicações e Informática",
    "Mestrado em Engenharia do Produto",
    "Mestrado em Engenharia e Ciência de Dados",
    "Mestrado em Engenharia e Gestão da Qualidade",
    "Mestrado em Engenharia e Gestão de Operações",
    "Mestrado em Engenharia e Gestão de Sistemas de Informação",
    "Mestrado em Engenharia e Gestão Industrial",
    "Mestrado em Engenharia Eletrónica Industrial e Computadores",
    "Mestrado em Engenharia Física",
    "Mestrado em Engenharia Humana",
    "Mestrado em Engenharia Informática",
    "Mestrado em Engenharia Mecânica",
    "Mestrado em Engenharia Mecatrónica",
    "Mestrado em Engenharia Química e Biológica",
    "Mestrado em Engenharia Têxtil",
    "Mestrado em Engenharia Urbana",
    "Mestrado em Gestão de Projetos de Engenharia",
    "Mestrado em Inteligência Artificial",
    "Mestrado em Micro e Nano Tecnologias",
    "Mestrado em Modelação de Informação na Construção de Edifícios - BIM A+",
    "Mestrado em Redes de Computadores",
    "Mestrado em Sistemas de Informação",
    "Mestrado em Sustentabilidade do Ambiente Construído",
    "Mestrado em Tecnologia e Ciência Alimentar",
    "Mestrado em Tecnologias Interativas"
  ]

  @doc "Returns every course, with \"Outro\" last."
  def list, do: @courses ++ [@other]

  @doc "The option for courses that are not in the list."
  def other, do: @other

  @doc """
  Returns the courses that contain every word of `query`, ignoring case and accents.
  "Outro" is always included, so there is always something to pick.
  """
  def search(query) do
    words = query |> normalize() |> String.split()

    matches =
      Enum.filter(@courses, fn course ->
        name = normalize(course)
        Enum.all?(words, &String.contains?(name, &1))
      end)

    matches ++ [@other]
  end

  defp normalize(text) do
    text
    |> String.normalize(:nfd)
    |> String.replace(~r/\p{Mn}/u, "")
    |> String.downcase()
  end
end
