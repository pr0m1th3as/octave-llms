# Large Language Models for GNU Octave

**Requires** GNU Octave **>= 11.1** &nbsp;|&nbsp; [`datatypes`](https://github.com/pr0m1th3as/datatypes) **>= 1.6.3** &nbsp;|&nbsp; a running [Ollama](https://ollama.org/) server

**Where it is going:** [`ROADMAP.md`](ROADMAP.md)

**Content:**

1. [About](#1-about)
2. [Documentation](#2-documentation)
3. [Where it is going](#3-where-it-is-going)
4. [Installation](#4-installation)
5. [Quick Guide](#5-quick-guide)

## 1. About

The **llms** package is a preliminary attempt to integrate support for LLM inference through the Octave language.  It provides the `ollama` handle class, which interfaces an Ollama server accessible either locally or over a network, and the `toolFunction` and `toolRegistry` classes, which describe Octave functions to a model and evaluate the calls it makes to them.  Inference runs in `query` mode for a single turn, in `chat` mode for a conversation, and in `embed` mode to generate embedding vectors; a reply can be constrained to a JSON schema so that it decodes as data rather than being parsed as text.  The `ollama` class relies on a customized version of the [`ollama.hpp`](https://github.com/jmont-dev/ollama-hpp) header only library writen by James Montgomery {[@jmont-dev](https://github.com/jmont-dev)}, the [`httplib`](https://github.com/yhirose/cpp-httplib) header library created by Yuji Hirose {[@yhirose](https://github.com/yhirose)}, the [`json.hpp`](https://github.com/nlohmann/json) header library written by Niels Lohmann {[@nlohmann](https://github.com/nlohmann)}, the [`Base64.hpp`](https://gist.github.com/tomykaira/f0fd86b6c73063283afe550bc5d77594) written by [@tomykaira](https://gist.github.com/tomykaira), and the [`fpng`](https://github.com/richgel999/fpng) library created by Rich Geldreich {[@richgel999](https://github.com/richgel999)}.

This package requires a recent GNU Octave (>=11.1) and the [`datatypes (>=1.6.3)`](https://github.com/pr0m1th3as/datatypes) package.  Of course, it further requires an  [Ollama](https://ollama.org/) server to handle the inference. The package also provides a function, namely `fig2base64`, to facilitate embedding Octave figures as images to the prompts send to vision-capable models. This is a work in progress, not every end point of the Ollama server's API has been implemented yet, but those already available work and have been tested with various models running either locally or over the network.  Where it is headed is set out in [`ROADMAP.md`](ROADMAP.md).

## 2. Documentation
All methods and properties of the `ollama` handle class are documented with [texinfo](https://www.gnu.org/software/texinfo/) format, which can be accessed from the Octave command with the `help` function.  Use dot notation to access the help of a particular method. For example:
```
help ollama             # class
help ollama.ollama      # constructor
help ollama.mode        # property
help ollama.listModels  # method
```

You can also find the entire documentation of the **llms** package at [https://pr0m1th3as.github.io/octave-llms/](https://pr0m1th3as.github.io/octave-llms/). Alternatively, you can build the online documentation locally using the [`pkg-octave-doc`](https://github.com/gnu-octave/pkg-octave-doc) package. Assuming both packages are installed and loaded, browse to any directory of your choice with *write* permission and run:
```
package_texi2html ("llms")
```


## 3. Where it is going

[`ROADMAP.md`](ROADMAP.md) sets out what is planned and why, ordered by what
unblocks what: the semantic analysis stack over the `statistics` package, then
the agent framework, and finally the two composed into local models fluent
enough in Octave to be useful.
It is equally explicit about what is out of scope — no training, no hosted APIs,
no reimplementation of `statistics` — each with the reason it was ruled out.

## 4. Installation
To install the latest release, you need Octave (>=11.1.0) and the [`datatypes`](https://github.com/pr0m1th3as/datatypes) package (>=1.6.3) installed on your system. Install it by typing:
```
pkg install -forge llms
```
Install the latest dev version from the Octave command prompt by typing
```
pkg install "https://github.com/pr0m1th3as/octave-llms/archive/refs/heads/main.zip"
```
Load the package by typing
```
pkg load llms
```

## 5. Quick Guide

Make sure you have an ollama server instance running either locally
```
>> A = ollama
A =

  ollama interface in 'query' mode connected at: http://localhost:11434

              activeModel: ''
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: default

    There are 3 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.
    Use 'loadModel' to set an active model for inference.
```
or remotely
```
>> A = ollama ("http://192.168.5.18:11434")
A =

  ollama interface in 'query' mode connected at: http://192.168.5.18:11434

              activeModel: ''
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: default

    There are 3 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.
    Use 'loadModel' to set an active model for inference.
```
See available models with the `listModels` method.
```
>> listModels (A)
The following models are available in the ollama server:
  3x1 cell array

    {'qwen3.8:27b-q4_K_M'    }
    {'gpt-oss:20b'           }
    {'qwen3-embedding:latest'}
```
You can also list the available models in a table
```
>> listModels (A, 'table')
The following models are available in the ollama server:
  3x5 table

                                family        format     parameter    quantization       size
                              ___________    ________    _________    ____________    ___________

    qwen3.8:27b-q4_K_M        {'qwen35' }    {'gguf'}    {'27.3B'}    {'Q4_K_M'  }    1.77419e+10
    gpt-oss:20b               {'gpt-oss'}    {'gguf'}    {'20.9B'}    {'MXFP4'   }    1.37934e+10
    qwen3-embedding:latest    {'qwen3'  }    {'gguf'}    {'7.6B' }    {'Q4_K_M'  }    4.67681e+09
```
Set or remove custom options to be parsed to the model for inference.
```
>> setOptions (A, 'num_ctx', 8192)
>> A
A =

  ollama interface in 'query' mode connected at: http://192.168.5.18:11434

              activeModel: ''
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: custom

    There are 3 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.
    Use 'loadModel' to set an active model for inference.
>> setOptions (A, 'num_ctx', [])
>> A
A =

  ollama interface in 'query' mode connected at: http://192.168.5.18:11434

              activeModel: ''
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: default

    There are 3 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.
    Use 'loadModel' to set an active model for inference.
```
If you need another model, you can ask your ollama server to download it directly from the Ollama library with:
```
>> pullModel (A, 'smollm2:135m')
>> A
A =

  ollama interface in 'query' mode connected at: http://192.168.5.18:11434

              activeModel: ''
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: default

    There are 4 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.
    Use 'loadModel' to set an active model for inference.
>> listModels (A, 'table')
The following models are available in the ollama server:
  4x5 table

                                family        format      parameter     quantization       size
                              ___________    ________    ___________    ____________    ___________

    smollm2:135m              {'llama'  }    {'gguf'}    {'134.52M'}    {'F16'     }    2.70899e+08
    qwen3.8:27b-q4_K_M        {'qwen35' }    {'gguf'}    {'27.3B'  }    {'Q4_K_M'  }    1.77419e+10
    gpt-oss:20b               {'gpt-oss'}    {'gguf'}    {'20.9B'  }    {'MXFP4'   }    1.37934e+10
    qwen3-embedding:latest    {'qwen3'  }    {'gguf'}    {'7.6B'   }    {'Q4_K_M'  }    4.67681e+09
```
Set an active model before starting inference (either by name or by linear index) either by directly setting the parameter or with the `loadModel` method.  Loading a model reads its capabilities from the server, and turns thinking on for a model that can think.
```
>> A.activeModel = 'gpt-oss:20b'
A =

  ollama interface in 'query' mode connected at: http://192.168.5.18:11434

              activeModel: 'gpt-oss:20b'
             capabilities: completion, tools, thinking
                 thinking: true
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: default

    There are 4 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.

>> loadModel (A, 3)
>> A
A =

  ollama interface in 'query' mode connected at: http://192.168.5.18:11434

              activeModel: 'gpt-oss:20b'
             capabilities: completion, tools, thinking
                 thinking: true
              readTimeout: 300 (sec)
             writeTimeout: 300 (sec)
            systemMessage: 'default'
                  options: default

    There are 4 available models on this server.
    Use 'listModels' and 'listRunningModels' methods for more information.
```
Start inference in `query` mode:
````
>> txt = query (A, "Write a GNU Octave function to calculate the center of a circle from 3 points along its perimeter. Reply with the code only.")
txt = ```octave
function [cx, cy] = circle_center(p1, p2, p3)
  % circle_center - Calculate the center of a circle given three perimeter points.
  %
  %   [cx, cy] = circle_center(p1, p2, p3)
  %
  %   Input:
  %     p1, p2, p3 - 1x2 vectors [x y] of three distinct non‑collinear points.
  %
  %   Output:
  %     cx, cy     - coordinates of the circle's center. Returns NaN if the
  %                  points are collinear or invalid.
  %
  %   Example:
  %     [cx, cy] = circle_center([0 0], [1 0], [0 1]);  % returns [0.5 0.5]

  % Validate input
  if numel(p1) ~= 2 || numel(p2) ~= 2 || numel(p3) ~= 2
    error('Each input point must be a 1x2 vector [x y].');
  endif

  x1 = p1(1); y1 = p1(2);
  x2 = p2(1); y2 = p2(2);
  x3 = p3(1); y3 = p3(2);

  % Construct linear system A * [xc; yc] = b
  A = [ 2*(x2 - x1),  2*(y2 - y1);
        2*(x3 - x1),  2*(y3 - y1) ];

  b = [ x2^2 - x1^2 + y2^2 - y1^2;
        x3^2 - x1^2 + y3^2 - y1^2 ];

  % Check for singular matrix (collinear points)
  if abs(det(A)) < eps
    cx = NaN;
    cy = NaN;
    return;
  endif

  % Solve for center
  center = A \ b;
  cx = center(1);
  cy = center(2);
endfunction
```
````
`txt` holds the answer alone; a model that thinks also returns its thinking with `[txt, thinking] = query (...)`.  **Note** that `gpt-oss` got this one right: `circle_center ([0 0], [1 0], [0 1])` returns `0.5` and `0.5`.

Or choose another model and start a conversation in `chat` mode:
```
>> loadModel (A, 'qwen3.8:27b-q4_K_M')
>> txt = chat (A, "Why is the sky blue? Answer in two sentences.")
txt = Sunlight contains all colors, but when it enters Earth's atmosphere, the shorter blue wavelengths scatter off nitrogen and oxygen molecules far more strongly than the longer red and orange wavelengths (a process called Rayleigh scattering). This scattered blue light reaches our eyes from every direction, making the sky appear blue.
>> chat (A, "Can you explain a bit more about the relation of wavelength and scattering, in three sentences?")
Response:

In Rayleigh scattering, the intensity of scattered light is inversely
proportional to the fourth power of its wavelength (∝ 1/λ⁴), meaning
shorter wavelengths are scattered dramatically more than longer ones. This
happens because the gas molecules are far smaller than the light's
wavelength, so they act as tiny oscillating dipoles; higher-frequency
(shorter-wavelength) light drives them into stronger oscillations that
re-radiate energy much more efficiently. As a concrete example, blue light
at around 450 nm scatters roughly 10 times more strongly than red light at
around 650 nm, which is why the scattered sky light is dominated by blue.
```
At any point you can display the entire history or parts of it with the `showHistory` method:
```
>> showHistory (A)
User prompt:
Why is the sky blue? Answer in two sentences.
Model response:
Sunlight contains all colors, but when it enters Earth's atmosphere, the
shorter blue wavelengths scatter off nitrogen and oxygen molecules far
more strongly than the longer red and orange wavelengths (a process called
Rayleigh scattering). This scattered blue light reaches our eyes from
every direction, making the sky appear blue.
User prompt:
Can you explain a bit more about the relation of wavelength and
scattering, in three sentences?
Model response:
In Rayleigh scattering, the intensity of scattered light is inversely
proportional to the fourth power of its wavelength (∝ 1/λ⁴), meaning
shorter wavelengths are scattered dramatically more than longer ones. This
happens because the gas molecules are far smaller than the light's
wavelength, so they act as tiny oscillating dipoles; higher-frequency
(shorter-wavelength) light drives them into stronger oscillations that
re-radiate energy much more efficiently. As a concrete example, blue light
at around 450 nm scatters roughly 10 times more strongly than red light at
around 650 nm, which is why the scattered sky light is dominated by blue.
```
or clear the chat history and start over
```
>> clearHistory (A)
>> showHistory (A)
No chat history to show. Start a chat first.
```
### Structured output

Pass a scalar structure as a trailing argument and the model's reply is constrained to the JSON schema it describes, so the result decodes instead of having to be parsed.  Turn thinking off first: with thinking on, Ollama 0.33 returns a constrained reply from `qwen3.8` as its thinking and leaves the answer empty, and `gpt-oss` returns no constrained reply at all.
```
>> A.thinking = false;
>> format = struct ('type', 'object', ...
                    'properties', struct ('answer', struct ('type', 'number')), ...
                    'required', {{'answer'}});
>> txt = query (A, "How many moons has Mars?", format)
txt = {
"answer": 2
}
>> jsondecode (txt).answer
ans = 2
```
Without a schema the same question answers in prose:
```
>> txt = query (A, "How many moons has Mars?")
txt = Mars has **two** moons.

Their names are:
1.  **Phobos** (named after the Greek god of fear)
2.  **Deimos** (named after the Greek god of panic)

Both moons are small, irregularly shaped, and are likely captured asteroids.
```

### Tool calling

Describe an Octave function to the model with `toolFunction`, and collect several of them in a `toolRegistry`. Tool calling is available in `chat` mode and requires a model with tool capabilities.  The tool calls come as the third output of `chat`.
```
>> t = toolFunction ('add_numbers', 'Add two numbers and return their sum.', @(a, b) a + b);
>> t = addParameters (t, 'a', 'number', 'The first number');
>> t = addParameters (t, 'b', 'number', 'The second number');
>> A.tools = t;
>> [~, ~, toolCalls] = chat (A, "What is 1743 plus 2891? Use the add_numbers tool.");
>> jsonencode (toolCalls)
ans = {"id":"call_5nrdpjgj","function":{"index":0,"name":"add_numbers","arguments":{"a":1743,"b":2891}}}
```
Evaluate the calls and pass their output back to continue the conversation.
```
>> tool_output = evalFunction (t, toolCalls)
tool_output =
  1x2 cell array

    {'4634'}    {'add_numbers'}

>> chat (A, tool_output)
Response:

1743 plus 2891 equals **4634**.
```
A model may call several tools in one reply, or call them over several replies, so keep evaluating and answering until `toolCalls` comes back empty; `help ollama.chat` shows the loop.

### Embeddings

Load a model with embedding capabilities and `loadModel` switches the interface to `embed` mode.
```
>> B = ollama ("http://192.168.5.18:11434");
>> loadModel (B, 'qwen3-embedding:latest');
>> v = embed (B, {'the cat sat on the mat', 'a feline rested on a rug'});
>> size (v)
ans =

      2   4096
```
The result is an ordinary numeric matrix, which is what every distance, clustering and classification function in the [`statistics`](https://github.com/gnu-octave/statistics) package already takes.

This is a proof-of-concept side project. Leave a comment if you would like this kind of functionality for GNU Octave.  In the meantime, both [GNU Octave](https://octave.org/) and its extensive list of [Octave Packages](https://gnu-octave.github.io/packages/) are human-coded with loads of unit-testing and properly documented. Go visit if you are interested for some serious academic or production work.
