export type AiResult = {
  content: string;
  model: string;
  inputTokens: number;
  outputTokens: number;
  fallback: boolean;
};

const DEFAULT_MODEL = 'gemini-2.0-flash';

export async function generateGemini(prompt: string, temperature = 0.7): Promise<AiResult | null> {
  const apiKey = Deno.env.get('GEMINI_API_KEY');
  if (!apiKey) return null;
  const model = Deno.env.get('GEMINI_MODEL') ?? DEFAULT_MODEL;

  try {
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${apiKey}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: prompt }] }],
          generationConfig: {
            temperature,
            maxOutputTokens: 1024,
          },
        }),
      },
    );

    if (!response.ok) {
      const text = await response.text();
      console.error('Gemini error', response.status, text);
      return null;
    }

    const data = await response.json();
    const content = data?.candidates?.[0]?.content?.parts
      ?.map((part: { text?: string }) => part.text ?? '')
      .join('')
      .trim();
    if (!content) return null;

    return {
      content,
      model,
      inputTokens: data?.usageMetadata?.promptTokenCount ?? 0,
      outputTokens: data?.usageMetadata?.candidatesTokenCount ?? 0,
      fallback: false,
    };
  } catch (error) {
    console.error('Gemini request failed', error);
    return null;
  }
}

export function fallbackAdCopy(input: {
  product: string;
  condition: string;
  price: string;
  platform: string;
  details?: string;
}): AiResult {
  const details = input.details?.trim() ? `\n\n${input.details.trim()}` : '';
  return {
    content: `${input.product} — ${input.condition}

${input.price} à vista, com procedência conferida e IMEI validado.

• Aparelho revisado e pronto para uso
• Aceito troca com volta em dinheiro
• Entrega combinada no WhatsApp
• Garantia de 30 dias${details}

Chame no direct para ver fotos e combinar a entrega. ${input.platform}`,
    model: 'local-template',
    inputTokens: 0,
    outputTokens: 0,
    fallback: true,
  };
}

export function fallbackAssistantReply(message: string): AiResult {
  const lower = message.toLowerCase();
  let content =
    'Posso ajudar com três coisas: argumentos de negociação, contraproposta e resposta inicial. Me diga o modelo, o preço pedido e o estado do aparelho para eu montar a melhor abordagem.';

  if (lower.includes('iphone 11')) {
    content =
      'Boa oportunidade. Se o aparelho estiver com bateria acima de 85% e Face ID funcionando, eu começaria oferecendo R$ 480 e aceitaria até R$ 560. Destaque que você paga à vista e resolve na hora.';
  } else if (lower.includes('troca')) {
    content =
      'Deixe claro o valor do seu aparelho e o quanto falta em dinheiro. Peça fotos do estado real e confirme IMEI antes de fechar. Uma contraproposta objetiva funciona melhor que justificar demais.';
  } else if (lower.includes('desconto') || lower.includes('contraproposta')) {
    content =
      'Use o preço médio da região como âncora: “Vi modelos parecidos entre R$ 650 e R$ 720. Consigo fechar hoje por R$ 550, pagando à vista.”';
  }

  return {
    content,
    model: 'local-template',
    inputTokens: 0,
    outputTokens: 0,
    fallback: true,
  };
}

export function adPrompt(input: {
  product: string;
  condition: string;
  price: string;
  platform: string;
  details?: string;
}): string {
  return `Você é um especialista em anúncios de revenda de celulares no Brasil.
Gere um anúncio curto, persuasivo e honesto para a plataforma ${input.platform}.
Produto: ${input.product}
Condição: ${input.condition}
Preço: ${input.price}
Detalhes: ${input.details ?? 'não informados'}
Regras: não invente características, não prometa o que não foi informado, use português do Brasil, inclua chamada para WhatsApp e no máximo 900 caracteres.`;
}

export function assistantPrompt(message: string, history: { role: string; content: string }[]): string {
  const context = history
    .slice(-8)
    .map((item) => `${item.role === 'assistant' ? 'Assistente' : 'Usuário'}: ${item.content}`)
    .join('\n');
  return `Você é o assistente de negociação do BriquePRO, especializado em revenda de celulares.
Seja direto, prático e ético. Não invente dados, não incentive fraude e sempre recomende conferir o IMEI.
Histórico:
${context}
Usuário: ${message}
Responda em português do Brasil, em no máximo 700 caracteres, com uma recomendação acionável.`;
}
