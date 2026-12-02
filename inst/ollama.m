## Copyright (C) 2025-2026 Andreas Bertsatos <abertsatos@biol.uoa.gr>
##
## This program is free software; you can redistribute it and/or modify it under
## the terms of the GNU General Public License as published by the Free Software
## Foundation; either version 3 of the License, or (at your option) any later
## version.
##
## This program is distributed in the hope that it will be useful, but WITHOUT
## ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
## FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
## details.
##
## You should have received a copy of the GNU General Public License along with
## this program; if not, see <http://www.gnu.org/licenses/>.

classdef ollama < handle
  ## -*- texinfo -*-
  ## @deftp {llms} ollama
  ##
  ## An ollama object interface with a running ollama server.
  ##
  ## @qcode{ollama} is a scalar handle class object, which allows communication
  ## with an ollama server running either locally or across a network.  The
  ## heavy lifting, interfacing with the ollama API, is done by the compiled
  ## @code{__ollama__} function, which should not be called directly.
  ##
  ## An ollama interface object should be considered as a session to the ollama
  ## server by holding any user defined settings along with the chat history (if
  ## opted) and other custom parameters to be parsed to the LLM model during
  ## inference.  You can initialize several ollama interface objects pointing to
  ## the same ollama server and use them concurently to implement more complex
  ## schemes such as RAG, custom tooling, etc.
  ##
  ## @seealso{toolFunction, toolRegistry, fig2base64}
  ## @end deftp

  properties (Dependent = true)
    ## -*- texinfo -*-
    ## @deftp {ollama} {property} runningModels
    ##
    ## Display running models.
    ##
    ## Displays the models that are currently loaded in ollama server's memory.
    ##
    ## @end deftp
    runningModels

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} usage
    ##
    ## Usage of every request.
    ##
    ## A table with one row for each successful @code{query}, @code{chat} and
    ## @code{embed} request, in order, and the following variables:
    ##
    ## @itemize
    ## @item @qcode{Time}: the local time the response arrived, as a character
    ## vector in the format @qcode{'yyyy-mm-ddTHH:MM:SS'}.
    ## @item @qcode{Method}: @qcode{'query'}, @qcode{'chat'} or @qcode{'embed'}.
    ## @item @qcode{Model}: the model that answered.
    ## @item @qcode{PromptTokens}: the number of tokens in the request.
    ## @item @qcode{OutputTokens}: the number of tokens in the response.
    ## @item @qcode{TotalDuration}, @qcode{LoadDuration},
    ## @qcode{EvalDuration}: the total time of the request, the time spent
    ## loading the model and the time spent generating the response, in
    ## seconds.
    ## @item @qcode{StopReason}: why the model stopped, such as
    ## @qcode{'stop'} or @qcode{'length'}.
    ## @end itemize
    ##
    ## A value the server does not report is @qcode{NaN}, or empty for
    ## @qcode{StopReason}; an embedding has no output tokens, evaluation time or
    ## stop reason.  @qcode{responseStats} holds the full statistics of the
    ## last response only.  @qcode{usage} is read only; use @code{clearUsage}
    ## to empty it.  @code{clearHistory} does not affect it.
    ##
    ## @end deftp
    usage
  endproperties

  properties (GetAccess = public, Protected = true)
    ## -*- texinfo -*-
    ## @deftp {ollama} {property} mode
    ##
    ## Inference mode.
    ##
    ## Specifies the inference mode that the ollama interface object will use
    ## to send requests to the ollama server.  Currently, the @qcode{'query'},
    ## @qcode{'chat'}, and @qcode{'embed'} modes are implemented.  The
    ## @qcode{'embed'} mode is set by @code{loadModel} when the loaded model
    ## has embedding capabilities.
    ##
    ## @end deftp
    mode = 'query';

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} serverURL
    ##
    ## URL of the ollama server.
    ##
    ## Specifies the network IP address and the port at which the ollama
    ## interface object is connected to.
    ##
    ## @end deftp
    serverURL = '';

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} availableModels
    ##
    ## Display available models.
    ##
    ## Displays the models that are currently available in ollama server.
    ##
    ## @end deftp
    availableModels = {''};

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} capabilities
    ##
    ## Capabilities of the active model.
    ##
    ## A cell array of character vectors listing what the active model can do,
    ## as reported by the ollama server when the model is loaded, such as
    ## @qcode{'completion'}, @qcode{'vision'}, @qcode{'tools'},
    ## @qcode{'thinking'} or @qcode{'embedding'}.  Assigning @qcode{thinking}
    ## or @qcode{tools} is checked against it without contacting the server.
    ## It is empty when no model is active, and loading a model refreshes it.
    ## @qcode{capabilities} is read only.
    ##
    ## @end deftp
    capabilities = {};

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} responseStats
    ##
    ## Response Statistics of LLM.
    ##
    ## Contains various metrics about the last processed request and the
    ## response returned from the ollama server.
    ##
    ## @end deftp
    responseStats = struct ();

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} chatHistory
    ##
    ## Chat history of current session.
    ##
    ## Contains an @math{Nx1} structure array with one element per message of
    ## the chat session, in order, and the following fields:
    ##
    ## @itemize
    ## @item @qcode{role}: @qcode{'user'} for a prompt, @qcode{'assistant'}
    ## for a response of the model, or @qcode{'tool'} for the output of an
    ## evaluated tool.
    ## @item @qcode{content}: the text of the message.
    ## @item @qcode{thinking}: the model's thinking, empty if there is none.
    ## @item @qcode{toolCalls}: the model's tool calls as a structure array,
    ## empty if there are none.
    ## @item @qcode{images}: a cell array of base64 encoded images sent with a
    ## prompt, empty if there are none.
    ## @item @qcode{toolName}: the name of the tool whose output the message
    ## holds, empty for other messages.
    ## @end itemize
    ##
    ## The system message is not part of it.  By default, @qcode{chatHistory}
    ## is empty, and only the @code{chat} method adds to it.
    ##
    ## @end deftp
    chatHistory = struct ('role', {}, 'content', {}, 'thinking', {}, ...
                          'toolCalls', {}, 'images', {}, 'toolName', {});
  endproperties

  properties (GetAccess = public)
    ## -*- texinfo -*-
    ## @deftp {ollama} {property} activeModel
    ##
    ## The model to be used for any user request for inference.
    ##
    ## The name of the model that will be used for generating the response to
    ## the next user request.  This is empty upon construction and it must be
    ## specified before requesting any inference from the ollama server.
    ##
    ## @end deftp
    activeModel = '';

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} readTimeout
    ##
    ## Network read timeout.
    ##
    ## The time in seconds that the ollama interface object will wait for a
    ## server response before closing the connection with an error.
    ##
    ## @end deftp
    readTimeout = 300;

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} writeTimeout
    ##
    ## Network write timeout.
    ##
    ## The time in seconds that the ollama interface object will wait for a
    ## request to be successfully sent to the server before closing the
    ## connection with an error.
    ##
    ## @end deftp
    writeTimeout = 300;

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} options
    ##
    ## Custom options.
    ##
    ## A structure containing fields as optional parameters to be passed to a
    ## model for inference at runtime.  By default, this is an empty structure,
    ## in which case the model utilizes its default parameters as specified in
    ## the respective model file in the ollama server.  See the
    ## @code{setOptions} method for more information about the custom parameters
    ## you can specify.
    ##
    ## @end deftp
    options = struct ();

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} systemMessage
    ##
    ## System message.
    ##
    ## A character vector containing the system message, which may be used to
    ## provide crucial context and instructions that guide how the model behaves
    ## during your interactions.  By default, @qcode{systemMessage = 'default'},
    ## in which case the model utilizes its default system prompt as specified
    ## in the respective model file in the ollama server.  Specifying  a system
    ## message results in the @code{query} or @code{chat} methods parsing the
    ## customized system message to the model in every interaction.  The system
    ## message cannot be modified during a chat session.  Use dot notation to
    ## access and/or modify the default value of the system message.
    ##
    ## @end deftp
    systemMessage = 'default';

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} thinking
    ##
    ## Flag for thinking.
    ##
    ## A logical scalar or a character vector specifying the thinking status of
    ## the active model.  By default, the thinking status is set to @qcode{true}
    ## for capable models and to @qcode{false} for models that do not support
    ## thinking capabilities.  In special cases, where models support categorical
    ## states of thinking capabilities (such as the GPT-OSS model family), then
    ## you must specify the thinking status of your choice explicitly, because
    ## the default @qcode{true} value is ignored by the ollama server.  Unless
    ## an active model is set, the @qcode{thinking} property is empty.  Use dot
    ## notation to access and/or modify the default value of the thinking flag.
    ##
    ## Setting a value to the thinking flag when there is no active model or for
    ## an active model that does not have thinking capabilities results to an
    ## error.
    ##
    ## @end deftp
    thinking = [];

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} tools
    ##
    ## Function tools for tool-capable models.
    ##
    ## A @qcode{toolFunction} object or a @qcode{toolRegistry} object (merely an
    ## indexed collection of toolFunction objects), which are available to the
    ## active model explicitly during chat sessions.  By default, no tools are
    ## available.  Unless an active model capable of tool calling is set, the
    ## @qcode{tools} property is empty.  Moreover, tools can only be assigned
    ## when the active model is tool capable.  Use dot notation to access and/or
    ## assign a @qcode{toolFunction} object or a @qcode{toolRegistry} object,
    ## or an empty array, as in @code{@var{llm}.tools = []}, to remove them.
    ##
    ## @end deftp
    tools = [];

    ## -*- texinfo -*-
    ## @deftp {ollama} {property} muteThinking
    ##
    ## Flag for displaying thinking.
    ##
    ## A logical scalar specifying whether to print the model's thinking text
    ## or not.  It applies when no output argument is requested from the
    ## @code{query} and @code{chat} methods, and to the @code{showHistory}
    ## method; the thinking is returned as an output argument and kept in the
    ## chat history either way.  By default, @qcode{muteThinking} is
    ## @qcode{true}.  Use dot notation to access and/or modify the default
    ## value.
    ##
    ## @end deftp
    muteThinking = true;
  endproperties

  properties (Hidden, Access = private)
    ## Function answering every server request: '__ollama__', or a stand-in
    ## given to the constructor by the self-tests
    transport = @__ollama__;
    ## The rows of 'usage', one column each, preallocated in blocks
    usageLog = struct ('Time', {cell(0, 1)}, 'Method', {cell(0, 1)}, ...
                       'Model', {cell(0, 1)}, 'PromptTokens', zeros (0, 1), ...
                       'OutputTokens', zeros (0, 1), ...
                       'TotalDuration', zeros (0, 1), ...
                       'LoadDuration', zeros (0, 1), ...
                       'EvalDuration', zeros (0, 1), ...
                       'StopReason', {cell(0, 1)});
    usageCount = 0;
  endproperties

  methods (GetAccess = public)

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {@var{llm} =} ollama (@var{serverURL})
    ## @deftypefnx {ollama} {@var{llm} =} ollama (@var{serverURL}, @var{model})
    ## @deftypefnx {ollama} {@var{llm} =} ollama (@var{serverURL}, @var{model}, @var{mode})
    ##
    ## Create an ollama interface object.
    ##
    ## @code{@var{llm} = ollama (@var{serverURL})} creates an ollama interface
    ## object, which allows communication with an ollama server accesible at
    ## @var{serverURL}, which must be a character vector specifying a uniform
    ## resource locator (URL).  If @var{serverURL} is empty or @qcode{ollama} is
    ## called without any input arguments, then it defaults to
    ## @code{http://localhost:11434}.
    ##
    ## @code{@var{llm} = ollama (@var{serverURL}, @var{model})} also specifies
    ## the active model of the ollama interface @var{llm} which will be used for
    ## inference.  @var{model} must be a character vector specifying an existing
    ## model at the ollama server.  If the requested model is not available, or
    ## cannot be loaded, an error is raised.  Without @var{model}, no model is
    ## set active.  An active
    ## model is mandatory before starting any communication with the ollama
    ## server.  Use the @code{listModels} class method to see the all models
    ## available in the server instance that @var{llm} is interfacing with.  Use
    ## the @code{loadModel} method to set an active model in an ollama interface
    ## object that has been already created.
    ##
    ## @code{@var{llm} = ollama (@var{serverURL}, @var{model}, @var{mode})} also
    ## specifies the inference mode of the ollama interface.  @var{mode} can be
    ## specified as @qcode{'query'}, for generating responses to single prompts,
    ## @qcode{'chat'}, for starting a conversation with a model by retaining the
    ## entire chat history during inference, and @qcode{'embed'} for generating
    ## embedings for given prompts.  By default, the @code{ollama} interface is
    ## initialized in query mode, unless an embedding model has ben requested,
    ## in which case it defaults to embedding mode.  @qcode{'embed'} is only
    ## valid for embedding models, otherwise @code{ollama} returns an error.
    ## Loading an embedding model overrides any value specified in @var{mode}.
    ##
    ## @seealso{fig2base64}
    ## @end deftypefn
    function this = ollama (serverURL = [], model = '', mode = 'query', ...
                            varargin)
      ## Hidden option for the self-tests: a function standing in for the server
      if (! isempty (varargin))
        if (! (numel (varargin) == 2 && strcmp (varargin{1}, '__transport__')
               && is_function_handle (varargin{2})))
          error ("ollama: function called with too many inputs");
        endif
        this.transport = varargin{2};
      endif
      ## Parse inputs
      if (! any (strcmpi (mode, {'query', 'chat', 'embed'})))
        error ("ollama: unsupported mode option '%s'.", mode);
      endif
      this.mode = tolower (mode);
      if (isempty (serverURL))
        serverURL = "http://localhost:11434";
      elseif (ischar (serverURL))
        serverURL = serverURL;
      else
        error ("ollama: invalid serverURL input.");
      endif
      ## Get list of available models
      [out, err] = this.transport ('listModels', 'cellstr', ...
                                   'serverURL', serverURL);
      if (err)
        this = [];
        error ("ollama: server is inaccessible at %s.", serverURL);
      else
        this.availableModels = out;
        this.serverURL = serverURL;
      endif
      ## Make a model active (if requested AND if available)
      if (! isempty (model) && ischar (model) && isvector (model))
        caps = readCapabilities (this, model);
        this.activeModel = model;
        this.capabilities = caps;
        if (any (strcmp (caps, 'embedding')))
          [out, err] = this.transport ('loadModel', model, ...
                                       'embeddingModel', true, ...
                                       'serverURL', this.serverURL, ...
                                       'readTimeout', this.readTimeout, ...
                                       'writeTimeout', this.writeTimeout);
          this.mode = 'embed';
        else
          if (strcmp (this.mode, 'embed'))
            error ("ollama: '%s' is not an embedding model.", model);
          endif
          [out, err] = this.transport ('loadModel', model, ...
                                       'serverURL', this.serverURL, ...
                                       'readTimeout', this.readTimeout, ...
                                       'writeTimeout', this.writeTimeout);
        endif
        if (err)
          this.activeModel = '';
          this.capabilities = {};
          error ("ollama: model '%s' is not available.", model);
        endif
        ## Thinking is on by default for a model capable of it, unless
        ## mode == 'embed'
        if (! strcmp (this.mode, 'embed'))
          this.thinking = any (strcmp (caps, 'thinking'));
        endif
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {@var{list} =} listModels (@var{llm})
    ## @deftypefnx {ollama} {@var{list} =} listModels (@var{llm}, @var{outtype})
    ## @deftypefnx {ollama} {} listModels (@dots{})
    ##
    ## List available models in ollama server.
    ##
    ## @code{@var{list} = listModels (@var{llm})} returns a cell array of
    ## character vectors in @var{list} with the names of the models, which are
    ## available on the ollama server that @var{llm} interfaces with.  This is
    ## equivalent to accessing the @qcode{availableModels} property with the
    ## syntax @code{@var{list} = @var{llm}.availableModels}.
    ##
    ## @code{@var{list} = listModels (@var{llm}, @var{outtype})} also specifies
    ## the data type of the output argument @var{list}.  @var{outtype} must be a
    ## character vector with any of the following options:
    ##
    ## @itemize
    ## @item @qcode{'cellstr'} (default) returns @var{list} as a cell array of
    ## character vectors.  Use this option to see available models for selecting
    ## an active model for inference.
    ## @item @qcode{'json'} returns @var{list} as a character vector containing
    ## the json string response returned from the ollama server.  Use this
    ## option if you want to access all the details about the models available
    ## in the ollama server.
    ## @item @qcode{'table'} returns @var{list} as a table with a row for each
    ## available model, named after it, and the variables @qcode{family},
    ## @qcode{format}, @qcode{parameter} (the parameter count),
    ## @qcode{quantization} and @qcode{size} (in bytes).
    ## @end itemize
    ##
    ## @code{listModels (@dots{})} will display the output requested according
    ## to the previous syntaxes to the standard output instead of returning it
    ## to an output argument.  This syntax is not valid for the @qcode{'json'}
    ## option, which requires an output argument.
    ##
    ## @end deftypefn
    function [varargout] = listModels (this, outtype = 'cellstr')
      [list, err] = do_list_models (this, outtype, 'listModels');
      if (err)
        error (err);
      endif
      if (nargout > 0)
        varargout{1} = list;
      elseif (any (strcmp (outtype, {'cellstr', 'table'})))
        disp ("The following models are available in the ollama server:");
        disp (list);
      else
        error ("ollama.listModels: output argument is required for 'json'.");
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {@var{list} =} listRunningModels (@var{llm})
    ## @deftypefnx {ollama} {@var{list} =} listRunningModels (@var{llm}, @var{outtype})
    ## @deftypefnx {ollama} {} listRunningModels (@dots{})
    ##
    ## List currently running models in ollama server.
    ##
    ## @code{@var{list} = listRunningModels (@var{llm})} returns a cell array of
    ## character vectors in @var{list} with the names of the models, which are
    ## currently loaded in memory at the ollama server that @var{llm} interfaces
    ## with.  This is equivalent to accessing the @qcode{runningModels} property
    ## with the syntax @code{@var{list} = @var{llm}.runningModels}.
    ##
    ## @code{@var{list} = listRunningModels (@var{llm}, @var{outtype})} also
    ## specifies the data type of the output argument @var{list}.  @var{outtype}
    ## must be a character vector with any of the following options:
    ##
    ## @itemize
    ## @item @qcode{'cellstr'} (default) returns @var{list} as a cell array of
    ## character vectors.  Use this option to see which models are currently
    ## running on the ollama server for better memory management.
    ## @item @qcode{'json'} returns @var{list} as a character vector containing
    ## the json string response returned from the ollama server.  Use this
    ## option if you want to access all the details about currently running
    ## models.
    ## @item @qcode{'table'} returns @var{list} as a table with a row for each
    ## running model, named after it, and the variables @qcode{family},
    ## @qcode{format}, @qcode{parameter} (the parameter count),
    ## @qcode{quantization} and @qcode{size} (in bytes).
    ## @end itemize
    ##
    ## @code{listRunningModels (@dots{})} will display the output requested according
    ## to the previous syntaxes to the standard output instead of returning it
    ## to an output argument.  This syntax is not valid for the @qcode{'json'}
    ## option, which requires an output argument.
    ##
    ## @end deftypefn
    function [varargout] = listRunningModels (this, outtype = 'cellstr')
      [list, err] = do_list_models (this, outtype, 'listRunningModels');
      if (err)
        error (err);
      endif
      if (nargout > 0)
        varargout{1} = list;
      elseif (any (strcmp (outtype, {'cellstr', 'table'})))
        disp ("The following models are running in the ollama server:");
        disp (list);
      else
        error ("ollama.listRunningModels: output argument is required for 'json'.");
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} copyModel (@var{llm}, @var{source}, @var{target})
    ##
    ## Copy model in ollama server.
    ##
    ## @code{copyModel (@var{llm}, @var{source}, @var{target})} copies the model
    ## specified by @var{source} into a new model named after @var{target} in
    ## the ollama server interfaced by @var{llm}.  Both @var{source} and
    ## @var{target} must be character vectors, and @var{source} must specify an
    ## existing model in the ollama server.  If successful, the available models
    ## in the @qcode{@var{llm}.availableModels} property are updated, otherwise,
    ## an error is returned.
    ##
    ## Alternatively, @var{source} may also be an integer scalar value indexing
    ## an existing model in @qcode{@var{llm}.availableModels}.
    ##
    ## @end deftypefn
    function copyModel (this, model, newmodel)
      if (isnumeric (model))
        if (fix (model) != model)
          error ("ollama.copyModel: index must be an integer value.");
        elseif (model <= numel (this.availableModels) && model > 0)
          model = this.availableModels{model};
        else
          error (strcat ("ollama.copyModel: index to 'availableModels'", ...
                         " property is out of range."));
        endif
      elseif (! ischar (model) || isempty (model))
        error (strcat ("ollama.copyModel: MODEL must be a character", ...
                       " vector or an index to 'availableModels'."));
      endif
      if (! ischar (newmodel) || isempty (newmodel))
        error ("ollama.copyModel: NEWMODEL must be a character vector.");
      endif
      [out, err] = this.transport ('copyModel', {model, newmodel}, ...
                                   'serverURL', this.serverURL);
      if (err)
        error ("ollama.copyModel: MODEL could not be copied.");
      endif
      [out, err] = this.transport ('listModels', 'cellstr', ...
                                   'serverURL', this.serverURL);
      if (err)
        error ("ollama.copyModel: server is inaccessible at %s.", ...
               this.serverURL);
      endif
      this.availableModels = out;
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} deleteModel (@var{llm}, @var{target})
    ##
    ## Delete model in ollama server.
    ##
    ## @code{deleteModel (@var{llm}, @var{target})} deletes the model specified
    ## by @var{target} in the ollama server interfaced by @var{llm}.
    ## @var{source} can be either a character vector with the name of the model
    ## or an integer scalar value indexing an existing model in
    ## @qcode{@var{llm}.availableModels}.  If successful, the available models
    ## in the @qcode{@var{llm}.availableModels} property are updated, otherwise,
    ## an error is returned.  Deleting the active model clears it as
    ## @code{unloadModel} does.
    ##
    ## @end deftypefn
    function deleteModel (this, model)
      if (isnumeric (model))
        if (fix (model) != model)
          error ("ollama.deleteModel: index must be an integer value.");
        elseif (model <= numel (this.availableModels) && model > 0)
          model = this.availableModels{model};
        else
          error (strcat ("ollama.deleteModel: index to 'availableModels'", ...
                         " property is out of range."));
        endif
      elseif (! ischar (model) || isempty (model))
        error (strcat ("ollama.deleteModel: MODEL must be a character", ...
                       " vector or an index to 'availableModels'."));
      endif
      [out, err] = this.transport ('deleteModel', model, ...
                                   'serverURL', this.serverURL);
      if (err)
        error ("ollama.deleteModel: MODEL could not be deleted.");
      endif
      if (strcmp (model, this.activeModel))
        clearActiveModel (this);
      endif
      [out, err] = this.transport ('listModels', 'cellstr', ...
                                   'serverURL', this.serverURL);
      if (err)
        error ("ollama.deleteModel: server is inaccessible at %s.", ...
               this.serverURL);
      endif
      this.availableModels = out;
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} loadModel (@var{llm}, @var{target})
    ##
    ## Load model in ollama server.
    ##
    ## @code{loadModel (@var{llm}, @var{target})} loads the model specified by
    ## @var{target} in the ollama server interfaced by @var{llm}.  This syntax
    ## is equivalent to assigning a value to the @qcode{activeModel} property as
    ## in @qcode{@var{llm}.activeModel = @var{target}}.  If successful,
    ## the specified model is also set as the active model for inference in the
    ## @qcode{@var{llm}.activeModel} property.  @var{target} can be either a
    ## character vector with the name of the model or an integer scalar value
    ## indexing an existing model in @qcode{@var{llm}.availableModels}.
    ##
    ## Loading a model reads its capabilities from the server into the
    ## @qcode{capabilities} property, turns thinking on for a model capable of
    ## it, removes any @qcode{tools} the model cannot call, and switches to
    ## @qcode{'embed'} mode for an embedding model or from it for any other.
    ## If the server cannot describe the model, an error is raised and the
    ## interface is left as it was.  If the model cannot be loaded, an error is
    ## raised and no model is left active, as after @code{unloadModel}.
    ##
    ## You can load multiple models conncurently and you are only limited by the
    ## hardware specifications of the ollama server, which @var{llm} interfaces
    ## with.  However, since each time a new model is loaded it is also set as
    ## the active mode for inference, keep in mind that only a single model can
    ## be set active at a time for a given ollama interface object.  The active
    ## model for for inference will always be the latest loaded model.
    ##
    ## @end deftypefn
    function loadModel (this, model)
      if (isnumeric (model))
        if (fix (model) != model)
          error ("ollama.loadModel: index must be an integer value.");
        elseif (model <= numel (this.availableModels) && model > 0)
          model = this.availableModels{model};
        else
          error (strcat ("ollama.loadModel: index to 'availableModels'", ...
                         " property is out of range."));
        endif
      elseif (! ischar (model) || isempty (model))
        error (strcat ("ollama.loadModel: MODEL must be a character", ...
                       " vector or an index to 'availableModels'."));
      endif
      caps = readCapabilities (this, model);
      embedding = any (strcmp (caps, 'embedding'));
      [out, err] = this.transport ('loadModel', model, ...
                                   'embeddingModel', embedding, ...
                                   'serverURL', this.serverURL, ...
                                   'readTimeout', this.readTimeout, ...
                                   'writeTimeout', this.writeTimeout);
      if (err)
        clearActiveModel (this);
        error ("ollama.loadModel: MODEL could not be loaded.");
      endif
      this.activeModel = model;
      this.capabilities = caps;
      if (embedding)
        this.mode = 'embed';
        this.thinking = [];
      else
        ## A text model replacing an embedding model returns to query mode
        if (strcmp (this.mode, 'embed'))
          this.mode = 'query';
        endif
        ## Thinking is on by default for a model capable of it
        this.thinking = any (strcmp (caps, 'thinking'));
      endif
      if (! any (strcmp (caps, 'tools')))
        this.tools = [];
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} unloadModel (@var{llm}, @var{target})
    ##
    ## Unload model in ollama server.
    ##
    ## @code{unloadModel (@var{llm}, @var{target})} unloads the model specified
    ## by @var{target} from memory of the ollama server interfaced by @var{llm}.
    ## @var{target} can be either a character vector with the name of the model
    ## or an integer scalar value indexing an existing model in
    ## @qcode{@var{llm}.availableModels}.  Use this method to free resources in
    ## the ollama server.  By default, the ollama server unloads any idle model
    ## from memory after five minutes, unless otherwise instructed.
    ##
    ## If the model you unload is also the active model in the ollama interface
    ## object, then the @qcode{activeModel}, @qcode{capabilities},
    ## @qcode{thinking} and @qcode{tools} properties are also cleared, and
    ## @qcode{'embed'} mode returns to @qcode{'query'}.  You need to set an
    ## active model before inference.
    ##
    ## @end deftypefn
    function unloadModel (this, model)
      if (isnumeric (model))
        if (fix (model) != model)
          error ("ollama.unloadModel: index must be an integer value.");
        elseif (model <= numel (this.availableModels) && model > 0)
          model = this.availableModels{model};
        else
          error (strcat ("ollama.unloadModel: index to 'availableModels'", ...
                         " property is out of range."));
        endif
      elseif (! ischar (model) || isempty (model))
        error (strcat ("ollama.unloadModel: MODEL must be a character", ...
                       " vector or an index to 'availableModels'."));
      endif
      [out, err] = this.transport ('unloadModel', model, ...
                                   'serverURL', this.serverURL, ...
                                   'readTimeout', this.readTimeout, ...
                                   'writeTimeout', this.writeTimeout);
      if (err)
        error ("ollama.unloadModel: MODEL could not be unloaded.");
      elseif (strcmp (this.activeModel, model))
        clearActiveModel (this);
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} pullModel (@var{llm}, @var{target})
    ##
    ## Download model from the ollama library into ollama server.
    ##
    ## @code{pullModel (@var{llm}, @var{target})} downloads the model specified
    ## by @var{target} from the ollama library into the ollama server interfaced
    ## by @var{llm}.  If successful, the model is appended to list of available
    ## models in the @qcode{@var{llm}.availableModels} property.  @var{target}
    ## must be a character vector.
    ##
    ## @end deftypefn
    function pullModel (this, model)
      if (! (ischar (model) && isrow (model)))
        error ("ollama.pullModel: MODEL must be a character vector.");
      endif
      [out, err] = this.transport ('pullModel', model, ...
                                   'serverURL', this.serverURL, ...
                                   'readTimeout', this.readTimeout, ...
                                   'writeTimeout', this.writeTimeout);
      if (err)
        msg = strcat ("If you get a time out error, try to increase the", ...
                      " 'readTimeout' and 'writeTimeout' parameters\n", ...
                      "   to allow more time for ollama server to download", ...
                      " the requested model.");
        error ("ollama.pullModel: %s\n   %s", out, msg);
      endif
      [out, err] = this.transport ('listModels', 'cellstr', ...
                                   'serverURL', this.serverURL);
      if (err)
        error ("ollama.pullModel: server is inaccessible at %s.", ...
               this.serverURL);
      endif
      this.availableModels = out;
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} setOptions (@var{llm}, @var{name}, @var{value})
    ##
    ## Set custom options for model inference.
    ##
    ## @code{setOptions (@var{llm}, @var{name}, @var{value})} sets custom
    ## options to be parsed to the ollama server in order to tailor the
    ## behavior of the model according to specific needs.  The options must be
    ## specified as @var{name}, @var{value} paired arguments, where @var{name}
    ## is a character vector naming the option to be customized, and @var{value}
    ## can be either numeric or logical scalars depending on the values each
    ## option requires.
    ##
    ## The following options may be customized in any order as paired input
    ## arguments.
    ##
    ## @multitable @columnfractions 0.25 0.02 0.15 0.02 0.56
    ## @headitem @var{name} @tab @tab @var{value} @tab @tab @var{description}
    ## @item @qcode{'num_keep'} @tab @tab integer @tab @tab Specifies how many
    ## of the most recent tokens or responses should be kept in memory for
    ## generating the next output.  Higher values can improve relevance of the
    ## generated text by providing more context.
    ## @item @qcode{'seed'} @tab @tab integer @tab @tab Controls the randomness
    ## of token selection during text generation so that similar responses are
    ## reproduced for the same requests.
    ## @item @qcode{'num_predict'} @tab @tab integer @tab @tab Specifies the
    ## maximum number of tokens to predict when geneerating text.
    ## @item @qcode{'top_k'} @tab @tab integer @tab @tab Limits the number of
    ## possible choices for each next token when generating responses by
    ## specifying how many of the most likely options to consider.
    ## @item @qcode{'top_p'} @tab @tab double @tab @tab Sets the cumulative
    ## probability for nucleus sampling. It must be in the range @math{[0,1]}.
    ## @item @qcode{'min_p'} @tab @tab double @tab @tab Adjusts the sampling
    ## threshold in accordance with the model's confidence. Specifically, it
    ## scales the probability threshold based on the top token's probability,
    ## allowing the model to focus on high-confidence tokens when certain, and
    ## to consider a broader range of tokens when less confident.  It must be in
    ## the range @math{[0,1]}.
    ## @item @qcode{'typical_p'} @tab @tab double @tab @tab Controls how
    ## conventional or creative the responses from a language model will be.  A
    ## higher typical_p value results in more expected and standard responses,
    ## while a lower value allows for more unusual and creative outputs.  It
    ## must be in the range @math{[0,1]}.
    ## @item @qcode{'repeat_last_n'} @tab @tab integer @tab @tab Defines how far
    ## back the model looks to avoid repetition.
    ## @item @qcode{'temperature'} @tab @tab double @tab @tab Controls the
    ## randomness of the generated out by determining how the model leverages
    ## the raw likelihoods of the tokens under consideration for the next words
    ## in a sequence.  It ranges from 0 to 2 with higher values corresponding to
    ## more chaotic output.
    ## @item @qcode{'repeat_penalty'} @tab @tab double @tab @tab Adjusts the
    ## penalty for repeated phrases; higher values discourage repetition.
    ## @item @qcode{'presence_penalty'} @tab @tab double @tab @tab Controls the
    ## diversity of the generated text by penalizing new tokens based on whether
    ## they appear in the text so far.
    ## @item @qcode{'frequency_penalty'} @tab @tab double @tab @tab Controls how
    ## often the same words should be repeated in the generated text.
    ## @item @qcode{'penalize_newline'} @tab @tab logical @tab @tab Discourages
    ## the model from generating newlines in its responses.
    ## @item @qcode{'numa'} @tab @tab logical @tab @tab Allows for non-uniform
    ## memory access to enhance performance.  This can significantly improve
    ## processing speeds on multi-CPU systems.
    ## @item @qcode{'num_ctx'} @tab @tab integer @tab @tab Sets the context
    ## window length (in tokens) determining how much previous text the model
    ## considers.  This should be kept in mind especially in chat seesions.
    ## @item @qcode{'num_batch'} @tab @tab integer @tab @tab Controls the number
    ## of input samples processed in a single batch during model inference.
    ## Reducing this value can help prevent out-of-memory (OOM) errors when
    ## working with large models.
    ## @item @qcode{'num_gpu'} @tab @tab integer @tab @tab Specifies the number
    ## of GPU devices to use for computation.
    ## @item @qcode{'main_gpu'} @tab @tab integer @tab @tab Specified which GPU
    ## device to use for inference.
    ## @item @qcode{'use_mmap'} @tab @tab logical @tab @tab Allows for
    ## memory-mapped file access, which can improve performance by enabling
    ## faster loading of model weights from disk.
    ## @item @qcode{'num_thread'} @tab @tab integer @tab @tab Specifies the
    ## number of threads to use during model generation, allowing you to
    ## optimize performance based on your CPU's capabilities.
    ## @end multitable
    ##
    ## Specified customized options are preserved in the ollama interface object
    ## for all subsequent requests for inference until they are altered or reset
    ## to the model's default value by removing them.  To remove a custom option
    ## pass an empty value to the @var{name}, @var{value} paired argument, as in
    ## @code{setOptions (@var{llm}, 'seed', [])}.
    ##
    ## Use the @code{showOptions} method to display any custom options that may
    ## be currently set in the ollama interface object.  Alternatively, you can
    ## retrieve the custom options as a structure through the @qcode{options}
    ## property as in @code{@var{opts} = @var{llm}.options}, where each field in
    ## @var{opts} refers to a custom property  If no custom options are set,
    ## then @var{opts} is an empty structure.
    ##
    ## You can also set or clear a single custom option with direct assignment
    ## to the @qcode{options} property of the ollama interface object by passing
    ## the @var{name}, @var{value} paired argument as a 2-element cell array.
    ## The equivalent syntax of @code{setOptions (@var{llm}, 'seed', []} is
    ## @code{@var{llm}.options = @{'seed', []@}}.
    ##
    ## @end deftypefn
    function setOptions (this, varargin)
      if (mod (numel (varargin), 2) != 0)
        error ("ollama.setOptions: 'options' must be in Name-Value pairs.");
      endif
      while (! isempty (varargin))
        name = varargin{1};
        value = varargin{2};
        if (! ischar (name))
          error ("ollama.setOptions: NAME must be a character vector.");
        endif
        if (! isempty (value))
          if (! (isscalar (value) && (isnumeric (value) || islogical (value))))
            error ("ollama.setOptions: VALUE must be a numeric or logical scalar.");
          endif
        endif
        switch (name)
          case 'num_keep'
            if (isempty (value))
              if (isfield (this.options, 'num_keep'))
                this.options = rmfield (this.options, 'num_keep');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.num_keep = value;
            else
              error ("ollama.setOptions: 'num_keep' must be a non-negative integer.");
            endif
          case 'seed'
            if (isempty (value))
              if (isfield (this.options, 'seed'))
                this.options = rmfield (this.options, 'seed');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.seed = value;
            else
              error ("ollama.setOptions: 'seed' must be a non-negative integer.");
            endif
          case 'num_predict'
            if (isempty (value))
              if (isfield (this.options, 'num_predict'))
                this.options = rmfield (this.options, 'num_predict');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.num_predict = value;
            else
              error ("ollama.setOptions: 'num_predict' must be a non-negative integer.");
            endif
          case 'top_k'
            if (isempty (value))
              if (isfield (this.options, 'top_k'))
                this.options = rmfield (this.options, 'top_k');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.top_k = value;
            else
              error ("ollama.setOptions: 'top_k' must be a non-negative integer.");
            endif
          case 'top_p'
            if (isempty (value))
              if (isfield (this.options, 'top_p'))
                this.options = rmfield (this.options, 'top_p');
              endif
            elseif (value >= 0 && value <= 1)
              this.options.top_p = value;
            else
              error ("ollama.setOptions: 'top_p' must be between 0 and 1.");
            endif
          case 'min_p'
            if (isempty (value))
              if (isfield (this.options, 'min_p'))
                this.options = rmfield (this.options, 'min_p');
              endif
            elseif (value >= 0 && value <= 1)
              this.options.min_p = value;
            else
              error ("ollama.setOptions: 'min_p' must be between 0 and 1.");
            endif
          case 'typical_p'
            if (isempty (value))
              if (isfield (this.options, 'typical_p'))
                this.options = rmfield (this.options, 'typical_p');
              endif
            elseif (value >= 0 && value <= 1)
              this.options.typical_p = value;
            else
              error ("ollama.setOptions: 'typical_p' must be between 0 and 1.");
            endif
          case 'repeat_last_n'
            if (isempty (value))
              if (isfield (this.options, 'repeat_last_n'))
                this.options = rmfield (this.options, 'repeat_last_n');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.repeat_last_n = value;
            else
              error ("ollama.setOptions: 'repeat_last_n' must be a non-negative integer.");
            endif
          case 'temperature'
            if (isempty (value))
              if (isfield (this.options, 'temperature'))
                this.options = rmfield (this.options, 'temperature');
              endif
            elseif (value >= 0 && value <= 2)
              this.options.temperature = value;
            else
              error ("ollama.setOptions: 'temperature' must be between 0 and 2.");
            endif
          case 'repeat_penalty'
            if (isempty (value))
              if (isfield (this.options, 'repeat_penalty'))
                this.options = rmfield (this.options, 'repeat_penalty');
              endif
            elseif (value >= 0)
              this.options.repeat_penalty = value;
            else
              error ("ollama.setOptions: 'repeat_penalty' must be positive.");
            endif
          case 'presence_penalty'
            if (isempty (value))
              if (isfield (this.options, 'presence_penalty'))
                this.options = rmfield (this.options, 'presence_penalty');
              endif
            elseif (value >= 0)
              this.options.presence_penalty = value;
            else
              error ("ollama.setOptions: 'presence_penalty' must be positive.");
            endif
          case 'frequency_penalty'
            if (isempty (value))
              if (isfield (this.options, 'frequency_penalty'))
                this.options = rmfield (this.options, 'frequency_penalty');
              endif
            elseif (value >= 0)
              this.options.frequency_penalty = value;
            else
              error ("ollama.setOptions: 'frequency_penalty' must be positive.");
            endif
          case 'penalize_newline'
            if (isempty (value))
              if (isfield (this.options, 'penalize_newline'))
                this.options = rmfield (this.options, 'penalize_newline');
              endif
            elseif (islogical (value))
              this.options.penalize_newline = value;
            else
              error ("ollama.setOptions: 'penalize_newline' must be logical.");
            endif
          case 'numa'
            if (isempty (value))
              if (isfield (this.options, 'numa'))
                this.options = rmfield (this.options, 'numa');
              endif
            elseif (islogical (value))
              this.options.numa = value;
            else
              error ("ollama.setOptions: 'numa' must be logical.");
            endif
          case 'num_ctx'
            if (isempty (value))
              if (isfield (this.options, 'num_ctx'))
                this.options = rmfield (this.options, 'num_ctx');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.num_ctx = value;
            else
              error ("ollama.setOptions: 'num_ctx' must be a non-negative integer.");
            endif
          case 'num_batch'
            if (isempty (value))
              if (isfield (this.options, 'num_batch'))
                this.options = rmfield (this.options, 'num_batch');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.num_batch = value;
            else
              error ("ollama.setOptions: 'num_batch' must be a non-negative integer.");
            endif
          case 'num_gpu'
            if (isempty (value))
              if (isfield (this.options, 'num_gpu'))
                this.options = rmfield (this.options, 'num_gpu');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.num_gpu = value;
            else
              error ("ollama.setOptions: 'num_gpu' must be a non-negative integer.");
            endif
          case 'main_gpu'
            if (isempty (value))
              if (isfield (this.options, 'main_gpu'))
                this.options = rmfield (this.options, 'main_gpu');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.main_gpu = value;
            else
              error ("ollama.setOptions: 'main_gpu' must be a non-negative integer.");
            endif
          case 'use_mmap'
            if (isempty (value))
              if (isfield (this.options, 'use_mmap'))
                this.options = rmfield (this.options, 'use_mmap');
              endif
            elseif (islogical (value))
              this.options.use_mmap = value;
            else
              error ("ollama.setOptions: 'use_mmap' must be logical.");
            endif
          case 'num_thread'
            if (isempty (value))
              if (isfield (this.options, 'num_thread'))
                this.options = rmfield (this.options, 'num_thread');
              endif
            elseif (fix (value) == value && value >= 0)
              this.options.num_thread = value;
            else
              error ("ollama.setOptions: 'num_thread' must be a non-negative integer.");
            endif
          otherwise
            error ("ollama.setOptions: invalid NAME for custom option.");
        endswitch
        ## Remove parsed arguments
        varargin(1:2) = [];
      endwhile
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} showOptions (@var{llm})
    ##
    ## Show custom options.
    ##
    ## @code{showOptions (@var{llm})} displays any custom options that may be
    ## specified in the ollama interface object @var{llm}.
    ##
    ## @end deftypefn
    function showOptions (this)
      opts = fieldnames (this.options);
      nopt = numel (opts);
      if (nopt)
        for i = 1:nopt
          name = sprintf ("'%s'", opts{i});
          value = this.options.(opts{i});
          if (islogical (value))
            if (value)
              value = 'true';
            else
              value = 'false';
            endif
            fprintf ("%+25s: '%s'\n", name, value);
          elseif (fix (value) == value)
            fprintf ("%+25s: %d\n", name, value);
          else
            fprintf ("%+25s: %f\n", name, value);
          endif
        endfor
      else
        disp ("No custom options are specified.");
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {} query (@var{llm}, @var{prompt})
    ## @deftypefnx {ollama} {} query (@var{llm}, @var{prompt}, @var{image})
    ## @deftypefnx {ollama} {} query (@var{llm}, @var{prompt}, @var{format})
    ## @deftypefnx {ollama} {} query (@var{llm}, @var{prompt}, @var{image}, @var{format})
    ## @deftypefnx {ollama} {@var{txt} =} query (@dots{})
    ## @deftypefnx {ollama} {[@var{txt}, @var{thinking}] =} query (@dots{})
    ## @deftypefnx {ollama} {} query (@var{llm})
    ##
    ## Query a model in ollama server.
    ##
    ## @code{query (@var{llm}, @var{prompt})} uses the @qcode{"api/generate"}
    ## API end point to make a request to the ollama server interfaced by
    ## @var{llm} to generate text based on the user's input specified in
    ## @var{prompt}, which must be a character vector.  When no output argument
    ## is requested, @code{query} prints the response text in the standard
    ## output (command window) with a custom display method so that words are
    ## not split between lines depending on the terminal size, preceded by the
    ## model's thinking when there is any and @qcode{muteThinking} is
    ## @qcode{false}.
    ##
    ## @code{query (@var{llm}, @var{prompt}, @var{image})} also specifies an
    ## image or multiple images to be passed to the model along with the user's
    ## prompt.  For a single image, @var{image} must be a character vector
    ## specifying either the filename of an image or a base64 encoded image.
    ## @code{query} distinguishes between the two by scanning @var{image} for
    ## a period character (@qcode{'.'}), which is commonly used as a separator
    ## between base-filename and extension, but it is an invalid character for
    ## base64 encoded strings.  For multiple images, @var{image} must be a cell
    ## array of character vectors, which can contain both multiple filenames and
    ## multiple base64 encoded string representations of images.  Image files
    ## are read and base64 encoded when @code{query} is called.
    ##
    ## @code{query (@var{llm}, @var{prompt}, @var{format})} also specifies a
    ## schema constraining the model's response to the structure it describes.
    ## @var{format} must be a scalar structure, which is rendered to a JSON
    ## schema with @code{jsonencode}, and it may be given either in place of
    ## @var{image} or following it.  A constrained response can be recovered
    ## with @code{jsondecode} instead of being parsed by inspection, which is
    ## what allows a model to be used as a source of data rather than of text.
    ##
    ## @example
    ## @group
    ## format = struct ('type', 'object', ...
    ##                  'properties', struct ('answer', ...
    ##                                        struct ('type', 'number')), ...
    ##                  'required', @{@{'answer'@}@});
    ## txt = query (llm, 'How many moons has Mars?', format);
    ## val = jsondecode (txt).answer;
    ## @end group
    ## @end example
    ##
    ## @code{@var{txt} = query (@dots{})} returns the generated text to the
    ## output argument @var{txt} instead of displaying it to the terminal for
    ## any of the previous syntaxes.  @var{txt} is always a character vector,
    ## whether thinking is enabled or not.
    ##
    ## @code{[@var{txt}, @var{thinking}] = query (@dots{})} also returns the
    ## model's thinking in @var{thinking}, a character vector which is empty
    ## when thinking is disabled or the model returned none.
    ##
    ## @code{query (@var{llm})} does not make a request to the ollama server,
    ## but it sets the @qcode{'mode'} property in the ollama interface object
    ## @var{llm} to @qcode{'query'} for future requests.  Use this syntax to
    ## switch from another interface mode to query mode without making a request
    ## to the server.
    ##
    ## An alternative method of calling the @code{query} method is by using
    ## direct subscripted reference to the ollama interface object @var{llm} as
    ## long as it is already set in query mode. The table below lists the
    ## equivalent syntaxes.
    ##
    ## @multitable @columnfractions 0.5 0.02 0.48
    ## @headitem @var{method calling} @tab @tab @var{object subscripted reference}
    ## @item @qcode{query (@var{llm}, @var{prompt})} @tab @tab
    ## @qcode{@var{llm}(@var{prompt})}
    ## @item @qcode{query (@var{llm}, @var{prompt}, @var{image})} @tab @tab
    ## @qcode{@var{llm}(@var{prompt}, @var{image})}
    ## @item @qcode{query (@var{llm}, @var{prompt}, @var{image})} @tab @tab
    ## @qcode{@var{llm}(@var{prompt}, @var{image})}
    ## @item @qcode{@var{txt} = query (@var{llm}, @var{prompt})} @tab @tab
    ## @qcode{@var{txt} = @var{llm}(@var{prompt})}
    ## @item @qcode{@var{txt} = query (@var{llm}, @var{prompt}, @var{image})}
    ## @tab @tab @qcode{@var{txt} = @var{llm}(@var{prompt}, @var{image})}
    ## @end multitable
    ##
    ## @end deftypefn
    function [varargout] = query (this, varargin)
      ## Check active model exists
      if (isempty (this.activeModel))
        error ("ollama.query: no model has been loaded yet.");
      elseif (any (strcmp (this.capabilities, 'embedding')))
        error ("ollama.query: '%s' is an embedding model; use 'embed'.", ...
               this.activeModel);
      endif
      ## Allow mode selection
      if (nargin < 2 && nargout == 0)
        this.mode = 'query';
        return;
      elseif (nargin < 2)
        error ("ollama.query: too few input arguments.");
      endif
      ## Validate user prompt
      if (nargin > 1)
        prompt = varargin{1};
        if (! (isvector (prompt) && ischar (prompt)))
          error ("ollama.query: PROMPT must be a character vector.");
        endif
        args = {'prompt', prompt};
      endif
      ## A trailing scalar structure specifies an output format schema
      nargs = nargin;
      fmtargs = {};
      if (nargin > 2 && isstruct (varargin{end}))
        [schema, err] = __schema__ (varargin{end});
        if (! isempty (err))
          error ("ollama.query: %s", err);
        endif
        fmtargs = {'format', schema};
        nargs -= 1;
      endif
      if (nargs > 3)
        error ("ollama.query: too many input arguments.");
      endif
      ## Validate any images
      if (nargs > 2)
        [images, err] = __images__ (varargin{2});
        if (! isempty (err))
          error ("ollama.query: %s", err);
        endif
        args = [args, {'imageBase64', images}];
      endif
      ## Append output format schema (if any)
      args = [args, fmtargs];
      ## Get thinking status
      if (islogical (this.thinking))
        if (this.thinking)
          think = 'true';
        else
          think = 'false';
        endif
      else
        think = this.thinking;
      endif
      ## Run inference
      [out, err] = this.transport ('model', this.activeModel, ...
                                   'serverURL', this.serverURL, ...
                                   'readTimeout', this.readTimeout, ...
                                   'writeTimeout', this.writeTimeout, ...
                                   'options', this.options, ...
                                   'systemMessage', this.systemMessage, ...
                                   'think', think, args{:});
      if (err)
        error ("ollama.query: %s", out);
      endif
      ## Decode json output
      this.responseStats = jsondecode (out);
      logUsage (this, 'query');
      txt = strtrim (this.responseStats.response);
      thinking = '';
      if (isfield (this.responseStats, 'thinking'))
        thinking = strtrim (this.responseStats.thinking);
      endif
      ## Return or print the response text
      if (nargout > 0)
        varargout = {txt, thinking};
      else
        if (! (isempty (thinking) || this.muteThinking))
          disp ("<thinking>");
          __disp__ (thinking);
          disp ("</thinking>\n");
        endif
        disp ("Response:\n");
        __disp__ (txt);
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {} chat (@var{llm}, @var{prompt})
    ## @deftypefnx {ollama} {} chat (@var{llm}, @var{prompt}, @var{image})
    ## @deftypefnx {ollama} {} chat (@var{llm}, @var{prompt}, @var{format})
    ## @deftypefnx {ollama} {} chat (@var{llm}, @{@var{tool_output}@})
    ## @deftypefnx {ollama} {@var{txt} =} chat (@dots{})
    ## @deftypefnx {ollama} {[@var{txt}, @var{thinking}, @var{toolCalls}] =} chat (@dots{})
    ## @deftypefnx {ollama} {} chat (@var{llm})
    ##
    ## Query a model in ollama server.
    ##
    ## @code{chat (@var{llm}, @var{prompt})} uses the @qcode{"api/chat"} API
    ## end point to make a request to the ollama server interfaced by
    ## @var{llm} to generate text based on the user's input specified in
    ## @var{prompt} along with all previous requests and responses, made by the
    ## user and models during the same chat session, which is stored in the
    ## @qcode{'chatHistory'} property of the ollama interface object @var{llm}.
    ## @var{prompt} must be a character vector specifying the content in the
    ## user's message parsed in the request as @qcode{"role":"user"}.  When no
    ## output argument is requested, @code{chat} prints the response text in the
    ## standard output (command window) with a custom display method so that
    ## words are not split between lines depending on the terminal size,
    ## preceded by the model's thinking when there is any and
    ## @qcode{muteThinking} is @qcode{false}, or prints the model's tool calls
    ## in JSON format when it makes any.  In either case, the prompt and the
    ## response are appended as messages to the chat history, which can be
    ## displayed with the @code{showHistory} method or returned as a structure
    ## array from @qcode{@var{llm}.chatHistory}.  If you want to start a new
    ## chat session,
    ## you can either clear the chat history with the @code{clearHistory} method
    ## or create a new ollama interface object.
    ##
    ## @code{chat (@var{llm}, @var{prompt}, @var{image})} also specifies an
    ## image or multiple images to be passed to the model along with the user's
    ## prompt.  For a single image, @var{image} must be a character vector
    ## specifying either the filename of an image or a base64 encoded image.
    ## @code{chat} distinguishes between the two by scanning @var{image} for
    ## a period character (@qcode{'.'}), which is commonly used as a separator
    ## between base-filename and extension, but it is an invalid character for
    ## base64 encoded strings.  For multiple images, @var{image} must be a cell
    ## array of character vectors, which can contain both multiple filenames and
    ## multiple base64 encoded string representations of images.  Image files
    ## are read when @code{chat} is called, and every image is stored base64
    ## encoded with its prompt in the chat history.
    ##
    ## @code{chat (@var{llm}, @var{tool_output})} syntax may be used to pass the
    ## output results of a single @qcode{toolFunction} object or multiple
    ## @qcode{toolFunction} objects contained in a @qcode{toolRegistry}, which
    ## have been evaluated after a previous @qcode{"tool_calls"} request by the
    ## model, to the next message.  This syntax requires the @var{tool_output}
    ## input argument to be an @math{Nx2} cell array of character vectors, in
    ## which the first column contains the output of each evaluated
    ## @qcode{toolFunction} object and the second column contains its respective
    ## function name.  Each row in @var{tool_output} corresponds to a separate
    ## function, when multiple @qcode{toolFunction} objects have been evaluated.
    ##
    ## @code{chat (@var{llm}, @var{prompt}, @var{format})} also specifies a
    ## schema constraining the model's response to the structure it describes,
    ## as in the @code{query} method.  @var{format} must be a scalar structure,
    ## which is rendered to a JSON schema with @code{jsonencode}, and it may be
    ## given either in place of @var{image} or following it.
    ##
    ## @code{@var{txt} = chat (@dots{})} returns the generated text to the
    ## output argument @var{txt} instead of displaying it to the terminal for
    ## any of the previous syntaxes.  @var{txt} is always a character vector,
    ## whether thinking is enabled or not.
    ##
    ## @code{[@var{txt}, @var{thinking}, @var{toolCalls}] = chat (@dots{})}
    ## also returns the model's thinking in @var{thinking}, a character vector
    ## which is empty when there is none, and the model's tool calls in
    ## @var{toolCalls}, a structure array which is empty when the model makes
    ## none.  @var{toolCalls} can be passed to the @code{evalFunction} method of
    ## the @qcode{toolFunction} or @qcode{toolRegistry} object assigned to
    ## @qcode{tools}, whose output is the @var{tool_output} for the next call to
    ## @code{chat}.  A model may call several tools in one reply, or call them
    ## one reply at a time, so the calls are evaluated and their output returned
    ## until the model answers with none, as in the following example.
    ##
    ## @example
    ## @group
    ## f = toolFunction ('factor', ...
    ##                   'Return the prime factors of an integer.', @@factor);
    ## f = addParameters (f, 'n', 'integer', 'The integer to factor.');
    ## p = toolFunction ('isprime', ...
    ##                   'Return true if an integer is prime.', @@isprime);
    ## p = addParameters (p, 'n', 'integer', 'The integer to test.');
    ## reg = toolRegistry (f, p);
    ## llm = ollama ([], 'gpt-oss:20b', 'chat');
    ## llm.tools = reg;
    ## [txt, ~, toolCalls] = chat (llm, ['Is 2027 prime, and what are', ...
    ##                                   ' the prime factors of 2026?']);
    ## while (! isempty (toolCalls))
    ##   [txt, ~, toolCalls] = chat (llm, evalFunction (reg, toolCalls));
    ## endwhile
    ## disp (txt)
    ## @end group
    ## @end example
    ##
    ## @code{chat (@var{llm})} does not make a request to the ollama server,
    ## but it sets the @qcode{'mode'} property in the ollama interface object
    ## @var{llm} to @qcode{'chat'} for future requests.  Use this syntax to
    ## switch from another interface mode to chat mode without making a request
    ## to the server.  Switching to chat mode does not clear any existing chat
    ## history in @var{llm}.
    ##
    ## An alternative method of calling the @code{chat} method is by using
    ## direct subscripted reference to the ollama interface object @var{llm} as
    ## long as it is already set in chat mode. The table below lists the
    ## equivalent syntaxes.
    ##
    ## @multitable @columnfractions 0.5 0.02 0.48
    ## @headitem @var{method calling} @tab @tab @var{object subscripted reference}
    ## @item @qcode{chat (@var{llm}, @var{prompt})} @tab @tab
    ## @qcode{@var{llm}(@var{prompt})}
    ## @item @qcode{chat (@var{llm}, @var{prompt}, @var{image})} @tab @tab
    ## @qcode{@var{llm}(@var{prompt}, @var{image})}
    ## @item @qcode{@var{txt} = chat (@var{llm}, @var{prompt})} @tab @tab
    ## @qcode{@var{txt} = @var{llm}(@var{prompt})}
    ## @item @qcode{@var{txt} = chat (@var{llm}, @var{prompt}, @var{image})}
    ## @tab @tab @qcode{@var{txt} = @var{llm}(@var{prompt}, @var{image})}
    ## @end multitable
    ##
    ## @end deftypefn
    function [varargout] = chat (this, varargin)
      ## Check active model exists
      if (isempty (this.activeModel))
        error ("ollama.chat: no model has been loaded yet.");
      elseif (any (strcmp (this.capabilities, 'embedding')))
        error ("ollama.chat: '%s' is an embedding model; use 'embed'.", ...
               this.activeModel);
      endif
      ## Allow mode selection
      if (nargin < 2 && nargout == 0)
        this.mode = 'chat';
        return;
      elseif (nargin < 2)
        error ("ollama.chat: too few input arguments.");
      endif
      ## A trailing scalar structure specifies an output format schema
      nargs = nargin;
      fmtargs = {};
      if (nargin > 2 && isstruct (varargin{end}))
        [schema, err] = __schema__ (varargin{end});
        if (! isempty (err))
          error ("ollama.chat: %s", err);
        endif
        fmtargs = {'format', schema};
        nargs -= 1;
      endif
      if (nargs > 3)
        error ("ollama.chat: too many input arguments.");
      endif
      ## Validate any images
      images = {};
      if (nargs > 2)
        [images, err] = __images__ (varargin{2});
        if (! isempty (err))
          error ("ollama.chat: %s", err);
        endif
      endif
      ## The new messages: a user prompt, or the outputs of evaluated tools
      prompt = varargin{1};
      if (ischar (prompt) && isvector (prompt))
        newmsg = struct ('role', 'user', 'content', prompt, 'thinking', '', ...
                         'toolCalls', [], 'images', {images}, 'toolName', '');
      elseif (isempty (this.tools))
        error ("ollama.chat: PROMPT must be a character vector.");
      elseif (iscellstr (prompt) && columns (prompt) == 2 && ! isempty (prompt))
        if (! isempty (images))
          error ("ollama.chat: IMAGE cannot be given with tool outputs.");
        endif
        ## Tool outputs answer the tool calls of the last reply
        H = this.chatHistory;
        if (isempty (H) || ! strcmp (H(end).role, 'assistant')
                        || isempty (H(end).toolCalls))
          error (strcat ("ollama.chat: tool outputs must answer the tool", ...
                         " calls of the model's last reply."));
        endif
        newmsg = struct ('role', 'tool', 'content', prompt(:,1), ...
                         'thinking', '', 'toolCalls', [], 'images', {{}}, ...
                         'toolName', prompt(:,2));
      else
        error (strcat ("ollama.chat: first input argument must be", ...
                       " either a character vector or a two-column", ...
                       " cell array of character vectors."));
      endif
      ## The request carries every message, tool calls in JSON format
      message = [this.chatHistory; newmsg];
      for i = find (! cellfun ('isempty', {message.toolCalls}))
        message(i).toolCalls = jsonencode (num2cell (message(i).toolCalls));
      endfor
      ## Get thinking status
      if (islogical (this.thinking))
        if (this.thinking)
          think = 'true';
        else
          think = 'false';
        endif
      else
        think = this.thinking;
      endif
      ## Handle tools
      if (isempty (this.tools))
        tools = "NA";
      elseif (isa (this.tools, 'toolFunction'))
        tools = jsonencode ({encodeFunction(this.tools)});
      else # it must be a toolRegistry
        tools = jsonencode (encodeRegistry(this.tools));
      endif
      ## Run inference
      [out, err] = this.transport ('model', this.activeModel, ...
                                   'serverURL', this.serverURL, ...
                                   'readTimeout', this.readTimeout, ...
                                   'writeTimeout', this.writeTimeout, ...
                                   'options', this.options, ...
                                   'message', message, ...
                                   'systemMessage', this.systemMessage, ...
                                   'think', think, 'tools', tools, fmtargs{:});
      if (err)
        error ("ollama.chat: %s", out);
      endif
      ## Decode json output
      this.responseStats = jsondecode (out, 'makeValidName', false);
      logUsage (this, 'chat');
      reply = this.responseStats.message;
      txt = strtrim (reply.content);
      thinking = '';
      if (isfield (reply, 'thinking'))
        thinking = strtrim (reply.thinking);
      endif
      toolCalls = [];
      if (! isempty (this.tools) && isfield (reply, 'tool_calls'))
        toolCalls = reply.tool_calls;
      endif
      ## Add the new messages and the response to the chat history
      this.chatHistory = [this.chatHistory; newmsg; ...
                          struct('role', 'assistant', 'content', txt, ...
                                 'thinking', thinking, ...
                                 'toolCalls', {toolCalls}, 'images', {{}}, ...
                                 'toolName', '')];
      ## Return or print the response
      if (nargout > 0)
        varargout = {txt, thinking, toolCalls};
      else
        if (! (isempty (thinking) || this.muteThinking))
          disp ("<thinking>");
          __disp__ (thinking);
          disp ("</thinking>\n");
        endif
        disp ("Response:\n");
        if (isempty (toolCalls))
          __disp__ (txt);
        else
          __json__ (toolCalls);
        endif
      endif
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {@var{vectors} =} embed (@var{llm}, @var{input})
    ## @deftypefnx {ollama} {@var{vectors} =} embed (@var{llm}, @var{input}, @var{dims})
    ##
    ## Generate embeddings.
    ##
    ## @code{@var{vectors} = embed (@var{llm}, @var{input})} generates embedding
    ## @var{vectors} corresponding to the user's @var{input}, which can either
    ## be a character vector or a cell array of character vectors.  By default,
    ## when @var{input} is a character vector, @var{vectors} is a row vector
    ## with its length specified by the model's default values, whereas if
    ## @var{input} is a cell array of character vectors, then @var{vectors} is a
    ## matrix with each row corresponding to a linearly indexed element of the
    ## cell array.
    ##
    ## @code{@var{vectors} = embed (@var{llm}, @var{input}, @var{dims})} also
    ## specifies the length of the generated embedding vectors.  @var{dims} must
    ## be a positive integer value, which overrides the default settings of the
    ## embedding model.
    ##
    ## In embedding mode, @code{@var{llm}(@var{input})} and
    ## @code{@var{llm}(@var{input}, @var{dims})} are equivalent to the syntaxes
    ## above.
    ##
    ## @end deftypefn
    function vectors = embed (this, input, dims = 0)
      ## Check active model exists and has embeding capabilities
      if (isempty (this.activeModel))
        error ("ollama.embed: no model has been loaded yet.");
      endif
      if (! strcmp (this.mode, 'embed'))
        error ("ollama.embed: active model has no embedding capabilities.");
      endif
      ## Check input
      if (isempty (input))
        error ("ollama.embed: INPUT cannot be empty.");
      endif
      if (ischar (input) && isvector (input) || isa (input, 'string'))
        input = cellstr (input);
      endif
      if (! iscellstr (input) || any (cellfun ('isempty', input)))
        error (strcat ("ollama.embed: INPUT must be a non-empty character", ...
                       " vector or a cell array of non-empty character vectors."));
      endif
      ## Check dims
      if (! isscalar (dims) || fix (dims) != dims || dims < 0)
        error ("ollama.embed: DIMS must be a nonnegative integer scalar value.");
      endif
      ## Run inference
      [out, err] = this.transport ('model', this.activeModel, ...
                                   'serverURL', this.serverURL, ...
                                   'readTimeout', this.readTimeout, ...
                                   'writeTimeout', this.writeTimeout, ...
                                   'options', this.options, ...
                                   'input', input, 'dimensions', int16 (dims));
      if (err)
        error ("ollama.embed: %s", out);
      endif
      ## Decode json output
      this.responseStats = jsondecode (out, 'makeValidName', false);
      logUsage (this, 'embed');
      ## Return embedding vectors
      vectors = this.responseStats.embeddings;
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} showStats (@var{llm})
    ##
    ## Show response statistics.
    ##
    ## @code{showStats (@var{llm})} displays the response statistics of the last
    ## response returned from the ollama server interfaced by @var{llm}.  The
    ## type of request (e.g. query, chat, embed) does not alter the displayed
    ## statistics, which include the following parameters:
    ##
    ## @itemize
    ## @item total duration: the total time in seconds to process the request
    ## and return the response.
    ## @item load duration: the time in seconds to load the user's request into
    ## the model.
    ## @item evaluation duration: the time in seconds for the model to generate
    ## the response base on the user's request.
    ## @item prompt count: the number of tokens comprising the user's request.
    ## @item evaluation count: the number of tokens comprising the model's
    ## response.
    ## @end itemize
    ##
    ## @end deftypefn
    function showStats (this)
      RS = this.responseStats;
      if (isempty (fieldnames (RS)))
        disp ("No stats to show. Make a query first or start a chat.");
        return;
      endif
      ## An embedding reply carries no time stamp and no evaluation figures,
      ## so only the figures present are shown
      if (isfield (RS, 'created_at'))
        fprintf ("\n  Query answered by '%s' at: %s\n\n", ...
                 RS.model, RS.created_at);
      else
        fprintf ("\n  Request answered by '%s'\n\n", RS.model);
      endif
      stats = {'total_duration', 'Total duration', '%+25s: %0.2f (sec)\n';
               'load_duration', 'Load duration', '%+25s: %0.2f (sec)\n';
               'eval_duration', 'Evaluation duration', '%+25s: %0.2f (sec)\n';
               'prompt_eval_count', 'Prompt count', '%+25s: %d (tokens)\n';
               'eval_count', 'Evaluation count', '%+25s: %d (tokens)\n'};
      for i = 1:rows (stats)
        if (isfield (RS, stats{i,1}))
          val = RS.(stats{i,1});
          if (i < 4)
            val = round (val / 1e+7) / 100;
          endif
          fprintf (stats{i,3}, stats{i,2}, val);
        endif
        if (i == 3)
          fprintf ("\n");
        endif
      endfor
      fprintf ("\n");
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {} showHistory (@var{llm})
    ## @deftypefnx {ollama} {} showHistory (@var{llm}, @qcode{'all'})
    ## @deftypefnx {ollama} {} showHistory (@var{llm}, @qcode{'last'})
    ## @deftypefnx {ollama} {} showHistory (@var{llm}, @qcode{'first'})
    ## @deftypefnx {ollama} {} showHistory (@var{llm}, @var{idx})
    ##
    ## Display chat history.
    ##
    ## @code{showHistory (@var{llm})} displays the entire chat history stored in
    ## the ollama interface object @var{llm} in chronological order, one turn
    ## after another.  A turn is a user's prompt and every message that follows
    ## it up to the next prompt: the model's responses, any tool calls it made
    ## and the outputs of the evaluated tools.  The number of images sent with a
    ## prompt is listed below it, and the model's thinking is shown unless
    ## @qcode{muteThinking} is @qcode{true}.
    ##
    ## @code{showHistory (@var{llm}, @qcode{'all'})} is exactly the same as
    ## @code{showHistory (@var{llm})}.
    ##
    ## @code{showHistory (@var{llm}, @qcode{'last'})} displays only the last
    ## turn of the current chat session.
    ##
    ## @code{showHistory (@var{llm}, @qcode{'first'})} displays only the first
    ## turn of the current chat session.
    ##
    ## @code{showHistory (@var{llm}, @var{idx})} displays the turns specified
    ## by @var{idx}, which must be a positive integer scalar or vector indexing
    ## the turns of the current chat session.
    ##
    ## @code{showHistory} is explicitly used for displaying the chat history and
    ## does not return any output argument.  If you want to retrieve the chat
    ## history as a structure array, you can access the @qcode{chatHistory}
    ## property directly, as in @code{@var{hdata} = @var{llm}.chatHistory}.
    ##
    ## @end deftypefn
    function showHistory (this, idx = 'all')
      H = this.chatHistory;
      if (isempty (H))
        disp ("No chat history to show. Start a chat first.");
        return;
      endif
      ## Each turn starts with a user message
      first = find (strcmp ({H.role}, 'user'));
      last = [first(2:end) - 1, numel(H)];
      nturns = numel (first);
      if (strcmp (idx, 'all'))
        index = 1:nturns;
      elseif (strcmp (idx, 'first'))
        index = 1;
      elseif (strcmp (idx, 'last'))
        index = nturns;
      elseif (isnumeric (idx) && isvector (idx) && all (fix (idx) == idx) &&
              all (idx > 0) && all (idx <= nturns))
        index = idx(:)';
      else
        error ("ollama.showHistory: invalid IDX input.");
      endif
      for t = index
        for m = H(first(t):last(t))'
          switch (m.role)
            case 'user'
              disp ("User prompt:");
              __disp__ (m.content);
              nimg = numel (m.images);
              if (nimg == 1)
                disp ("\n User supplied 1 image.");
              elseif (nimg > 1)
                printf ("\n User supplied %d images.\n", nimg);
              endif
            case 'tool'
              printf ("Output of tool '%s':\n", m.toolName);
              __disp__ (m.content);
            otherwise
              disp ("Model response:");
              if (! (isempty (m.thinking) || this.muteThinking))
                disp ("<thinking>");
                __disp__ (m.thinking);
                disp ("</thinking>\n\nResponse:\n");
              endif
              if (isempty (m.toolCalls))
                __disp__ (m.content);
              else
                __json__ (m.toolCalls);
              endif
          endswitch
        endfor
      endfor
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn  {ollama} {} clearHistory (@var{llm})
    ## @deftypefnx {ollama} {} clearHistory (@var{llm}, @qcode{'all'})
    ## @deftypefnx {ollama} {} clearHistory (@var{llm}, @qcode{'last'})
    ## @deftypefnx {ollama} {} clearHistory (@var{llm}, @qcode{'first'})
    ## @deftypefnx {ollama} {} clearHistory (@var{llm}, @var{idx})
    ##
    ## Clear chat history.
    ##
    ## @code{clearHistory (@var{llm})} deletes the entire chat history in the
    ## ollama interface object @var{llm}.  Use this method to initialize a new
    ## chat session.
    ##
    ## @code{clearHistory (@var{llm}, @qcode{'all'})} is exactly the same as
    ## @code{clearHistory (@var{llm})}.
    ##
    ## @code{clearHistory (@var{llm}, @qcode{'last'})} deletes the last turn
    ## from the current chat session: the last prompt and every message that
    ## follows it.  Use this option if you want to rephrase or modify the last
    ## request without clearing the entire chat history.
    ##
    ## @code{clearHistory (@var{llm}, @qcode{'first'})} deletes only the first
    ## turn from the current chat session.  Use this option if you want to
    ## discard the initial user-model interaction in order to experiment with
    ## the model's context size.
    ##
    ## @code{clearHistory (@var{llm}, @var{idx})} deletes the turns specified
    ## by @var{idx}, which must be a positive integer scalar or vector of unique
    ## values indexing the turns of the current chat session.
    ##
    ## A turn is a user's prompt and every message that follows it up to the
    ## next prompt, so deleting a turn also deletes any images sent with its
    ## prompt, and never separates a tool call from the output of its tool.
    ##
    ## @end deftypefn
    function clearHistory (this, idx = 'all')
      H = this.chatHistory;
      if (isempty (H))
        return;
      elseif (strcmp (idx, 'all'))
        this.chatHistory = H([]);
        return;
      endif
      ## Each turn starts with a user message
      first = find (strcmp ({H.role}, 'user'));
      last = [first(2:end) - 1, numel(H)];
      nturns = numel (first);
      if (strcmp (idx, 'first'))
        drop = 1;
      elseif (strcmp (idx, 'first'))
        drop = 1;
      elseif (strcmp (idx, 'last'))
        drop = nturns;
      elseif (isnumeric (idx) && isvector (idx) && all (fix (idx) == idx) &&
              all (idx > 0) && all (idx <= nturns) &&
              numel (unique (idx)) == numel (idx))
        drop = idx;
      else
        error ("ollama.clearHistory: invalid IDX input.");
      endif
      keep = true (numel (H), 1);
      for t = drop(:)'
        keep(first(t):last(t)) = false;
      endfor
      this.chatHistory = H(keep);
    endfunction

    ## -*- texinfo -*-
    ## @deftypefn {ollama} {} clearUsage (@var{llm})
    ##
    ## Clear usage.
    ##
    ## @code{clearUsage (@var{llm})} deletes every row of the @qcode{usage}
    ## table of the ollama interface object @var{llm}, leaving the chat history
    ## as it is.
    ##
    ## @end deftypefn
    function clearUsage (this)
      this.usageLog = structfun (@(col) col([]), this.usageLog, ...
                                 'UniformOutput', false);
      this.usageCount = 0;
    endfunction

  endmethods

  methods (Hidden)

    ## Class specific display methods
    function display (this)
      in_name = inputname (1);
      if (! isempty (in_name))
        fprintf ('%s =\n', in_name);
      endif
      disp (this);
    endfunction

    function disp (this)
      fprintf ("\n  ollama interface in '%s' mode connected at: %s\n\n", ...
               this.mode, this.serverURL);
      fprintf ("%+25s: '%s'\n", 'activeModel', this.activeModel);
      if (! isempty (this.capabilities))
        fprintf ("%+25s: %s\n", 'capabilities', ...
                 strjoin (this.capabilities, ', '));
      endif
      if (islogical (this.thinking))
        if (this.thinking)
          fprintf ("%+25s: true\n", 'thinking');
        else
          fprintf ("%+25s: false\n", 'thinking');
        endif
      elseif (ischar (this.thinking))
        fprintf ("%+25s: '%s'\n", 'thinking', this.thinking);
      endif
      fprintf ("%+25s: %d (sec)\n", 'readTimeout', this.readTimeout);
      fprintf ("%+25s: %d (sec)\n", 'writeTimeout', this.writeTimeout);
      if (length (this.systemMessage) <= 60)
        fprintf ("%+25s: '%s'\n", 'systemMessage', this.systemMessage);
      else
        fprintf ("%+25s: '%s...'\n", 'systemMessage', this.systemMessage(1:60));
      endif
      if (numel (fieldnames (this.options)))
        fprintf ("%+25s: %s\n\n", 'options', 'custom');
      else
        fprintf ("%+25s: %s\n\n", 'options', 'default');
      endif
      if (! isempty (this.availableModels))
        fprintf ("    There are %d available models on this server.\n", ...
                 numel (this.availableModels));
        fprintf (strcat ("    Use 'listModels' and 'listRunningModels'", ...
                         " methods for more information.\n"));
        if (isempty (this.activeModel))
          fprintf ("    Use 'loadModel' to set an active model for inference.\n");

        endif
      else
        fprintf ("    No available models on this server!\n");
        fprintf ("    Use 'pullModel' to download a model from the Ollama library.\n\n");
      endif
    endfunction

    ## Class specific subscripted reference
    function varargout = subsref (this, s)

      chain_s = s(2:end);
      s = s(1);
      switch (s.type)
        case '()' # Use this syntax for making a query
          if (isempty (s.subs))
            varargout{1} = this;
          else
            if (strcmp (this.mode, 'query'))
              if (nargout == 0)
                query (this, s.subs{:});
              else
                [varargout{1:nargout}] = query (this, s.subs{:});
              endif
            elseif (strcmp (this.mode, 'chat'))
              if (nargout == 0)
                chat (this, s.subs{:});
              else
                [varargout{1:nargout}] = chat (this, s.subs{:});
              endif
            else  # embed mode
              varargout{1} = embed (this, s.subs{:});
            endif
            return;
          endif

        case '{}'
          error ("ollama.subsref: '{}' invalid indexing for ollama object.");

        case '.'
          if (! ischar (s.subs))
            error ("ollama.subsref: '.' indexing requires a character vector.");
          endif
          switch (s.subs)
            case 'mode'
              out = this.mode;
            case 'serverURL'
              out = this.serverURL;
            case 'runningModels'
              [out, err] = this.transport ('listRunningModels', 'cellstr', ...
                                           'serverURL', this.serverURL);
              if (err)
                error ("ollama: server is inaccessible at %s.", ...
                       this.serverURL);
              endif
            case 'availableModels'
              out = this.availableModels;
            case 'capabilities'
              out = this.capabilities;
            case 'responseStats'
              out = this.responseStats;
            case 'usage'
              L = this.usageLog;
              k = (1:this.usageCount)';
              out = table (L.Time(k), L.Method(k), L.Model(k), ...
                           L.PromptTokens(k), L.OutputTokens(k), ...
                           L.TotalDuration(k), L.LoadDuration(k), ...
                           L.EvalDuration(k), L.StopReason(k), ...
                           'VariableNames', fieldnames (L)');
            case 'chatHistory'
              out = this.chatHistory;
            case 'activeModel'
              out = this.activeModel;
            case 'readTimeout'
              out = this.readTimeout;
            case 'writeTimeout'
              out = this.writeTimeout;
            case 'options'
              out = this.options;
            case 'systemMessage'
              out = this.systemMessage;
            case 'muteThinking'
              out = this.muteThinking;
            case 'thinking'
              out = this.thinking;
            case 'tools'
              out = this.tools;
            otherwise
              error ("ollama.subsref: unrecognized property: '%s'", s.subs);
          endswitch
      endswitch

      ## Chained references return every value they yield, which may be none
      if (isempty (chain_s))
        varargout{1} = out;
      else
        nout = nargout;
        if (nout == 0)
          nout = min (1, __nvalues__ (out, chain_s));
        endif
        [varargout{1:nout}] = subsref (out, chain_s);
      endif

    endfunction

    ## Number of values a reference yields, so that a chained reference into a
    ## property, as in {llm.chatHistory.role}, returns all of them
    function n = numArgumentsFromSubscript (this, s, context)
      n = 1;
      if (numel (s) < 2 || ! strcmp (s(1).type, '.'))
        return;
      endif
      n = __nvalues__ (subsref (this, s(1)), s(2:end));
    endfunction

    ## Class specific subscripted assignment
    function this = subsasgn (this, s, val)

      if (numel (s) > 1)
        error ("ollama.subsasgn: chained subscripts not allowed.");
      endif
      switch s.type
        case '()'
          error ("ollama.subsasgn: '()' invalid indexing for ollama object.");

        case '{}'
          error ("ollama.subsasgn: '{}' invalid indexing for ollama object.");

        case '.'
          if (! ischar (s.subs))
            error ("ollama.subsasgn: '.' indexing requires a character vector.");
          endif
          switch (s.subs)
            case 'mode'
              error ("ollama.subsasgn: 'mode' is read only.");
            case 'serverURL'
              error ("ollama.subsasgn: 'serverURL' is set at construction.");
            case 'runningModels'
              error ("ollama.subsasgn: 'runningModels' is read only.");
            case 'availableModels'
              error ("ollama.subsasgn: 'availableModels' is read only.");
            case 'capabilities'
              error ("ollama.subsasgn: 'capabilities' is read only.");
            case 'responseStats'
              error ("ollama.subsasgn: 'responseStats' is read only.");
            case 'usage'
              error ("ollama.subsasgn: 'usage' is read only.");
            case 'chatHistory'
              error ("ollama.subsasgn: 'chatHistory' is read only.");
            case 'activeModel'
              loadModel (this, val);
            case 'readTimeout'
              ## The backend takes a double, and Inf has no integer value
              if (isscalar (val) && isa (val, 'double') && isreal (val)
                                 && isfinite (val) && val > 0
                                 && fix (val) == val)
                this.readTimeout = val;
              else
                error (strcat ("ollama.subsasgn: 'readTimeout' must be", ...
                               " a finite positive integer of class double."));
              endif
            case 'writeTimeout'
              ## The backend takes a double, and Inf has no integer value
              if (isscalar (val) && isa (val, 'double') && isreal (val)
                                 && isfinite (val) && val > 0
                                 && fix (val) == val)
                this.writeTimeout = val;
              else
                error (strcat ("ollama.subsasgn: 'writeTimeout' must be", ...
                               " a finite positive integer of class double."));
              endif
            case 'options'
              if (iscell (val) && numel (val) == 2)
                setOptions (this, val{1}, val{2});
              else
                error (strcat ("ollama.subsasgn: 'options' must be", ...
                               " a 2-element cell array."));
              endif
            case 'systemMessage'
              if (ischar (val) && isvector (val))
                if (strcmp (this.mode, 'chat') && ! isempty (this.chatHistory))
                  error (strcat ("ollama.subsasgn: 'systemMessage' cannot", ...
                                 " be modified during a chat session."));
                endif
                this.systemMessage = val;
              else
                error (strcat ("ollama.subsasgn: 'systemMessage' must be", ...
                               " a character vector."));
              endif
            case 'muteThinking'
              if (isscalar (val) && islogical (val))
                this.muteThinking = val;
              else
                error (strcat ("ollama.subsasgn: 'muteThinking' must be", ...
                               " a logical scalar."));
              endif
            case 'thinking'
              if (isscalar (val) && islogical (val) || ischar (val) && isvector (val))
                if (isempty (this.activeModel))
                  error (strcat ("ollama.subsasgn: cannot assign 'thinking'", ...
                                 " without an active model."));
                endif
                ## Assign only if the active model is capable of thinking
                if (! any (strcmp (this.capabilities, 'thinking')))
                  error (strcat ("ollama.subsasgn: currently active", ...
                                 " model does not support 'thinking'"));
                endif
                this.thinking = val;
              else
                error (strcat ("ollama.subsasgn: 'thinking' must be either", ...
                               " a logical scalar or a character vector."));
              endif
            case 'tools'
              if (isa (val, 'toolFunction') || isa (val, 'toolRegistry'))
                if (isempty (this.activeModel))
                  error (strcat ("ollama.subsasgn: cannot assign", ...
                                 " 'tools' without an active model."));
                endif
                ## Assign only if the active model is capable of tool calling
                if (! any (strcmp (this.capabilities, 'tools')))
                  error (strcat ("ollama.subsasgn: currently active", ...
                                 " model does not support 'tools'"));
                endif
                this.tools = val;
              elseif (isnumeric (val) && isempty (val))
                this.tools = [];
              else
                error (strcat ("ollama.subsasgn: 'tools' must be a", ...
                               " 'toolFunction' or a 'toolRegistry'", ...
                               " object, or empty."));
              endif
            otherwise
              error ("ollama.subsasgn: unrecognized property: %s", s.subs);
          endswitch
      endswitch

    endfunction

  endmethods

  methods (Access = private)

    ## Append the statistics of the last response to the usage log
    function logUsage (this, method)
      RS = this.responseStats;
      n = this.usageCount + 1;
      L = this.usageLog;
      if (n > numel (L.Method))
        cap = max (16, 2 * numel (L.Method));
        for f = fieldnames (L)'
          if (iscell (L.(f{1})))
            L.(f{1})(end+1:cap,1) = {''};
          else
            L.(f{1})(end+1:cap,1) = NaN;
          endif
        endfor
      endif
      L.Time{n} = datestr (now (), 'yyyy-mm-ddTHH:MM:SS');
      L.Method{n} = method;
      L.Model{n} = this.activeModel;
      fields = {'prompt_eval_count', 'eval_count', 'total_duration', ...
                'load_duration', 'eval_duration'};
      cols = {'PromptTokens', 'OutputTokens', 'TotalDuration', ...
              'LoadDuration', 'EvalDuration'};
      scale = [1, 1, 1e-9, 1e-9, 1e-9];
      for i = 1:numel (fields)
        if (isfield (RS, fields{i}))
          L.(cols{i})(n) = double (RS.(fields{i})) * scale(i);
        else
          L.(cols{i})(n) = NaN;
        endif
      endfor
      if (isfield (RS, 'done_reason'))
        L.StopReason{n} = RS.done_reason;
      else
        L.StopReason{n} = '';
      endif
      this.usageLog = L;
      this.usageCount = n;
    endfunction

    ## Capabilities of MODEL as reported by the server
    function caps = readCapabilities (this, model)
      [out, err] = this.transport ('modelInfo', model, ...
                                   'serverURL', this.serverURL);
      if (err)
        error ("ollama: could not get MODEL info for '%s'", model);
      endif
      info = jsondecode (out);
      if (! isfield (info, 'capabilities'))
        error (strcat ("ollama: the server does not report the", ...
                       " capabilities of '%s'; a newer Ollama is", ...
                       " required."), model);
      endif
      caps = info.capabilities;
      if (isempty (caps))
        caps = {};
      endif
    endfunction

    ## No active model: the state after unloading or deleting it
    function clearActiveModel (this)
      this.activeModel = '';
      this.capabilities = {};
      this.thinking = [];
      this.tools = [];
      if (strcmp (this.mode, 'embed'))
        this.mode = 'query';
      endif
    endfunction

    ## Helper function for listing available and running models
    function [list, err] = do_list_models (this, mode, operation)
      list = {};
      err = '';
      if (! (ischar (mode) && isrow (mode)))
        err = sprintf ("ollama.%s: OUTTYPE must be a character vector.", ...
                       operation);
        return;
      elseif (! any (strcmp (mode, {'cellstr', 'json', 'table'})))
        err = sprintf ("ollama.%s: unsupported OUTTYPE '%s'.", operation, mode);
        return;
      endif
      return_table = strcmp (mode, 'table');
      if (return_table)
        mode = 'json';
      endif
      [list, failed] = this.transport (operation, mode, ...
                                       'serverURL', this.serverURL);
      if (failed)
        list = {};
        err = sprintf ("ollama.%s: server is inaccessible at %s.", ...
                       operation, this.serverURL);
        return;
      endif
      if (strcmp (mode, 'cellstr'))
        names = list;
      else
        ## The server adds fields to its model records from one version to
        ## the next, so only the fields shown are read, model by model.
        models = jsondecode (list).models;
        if (isempty (models))
          models = cell (0, 1);
        elseif (isstruct (models))
          models = num2cell (models);
        endif
        models = models(:);
        names = cellfun (@(m) m.model, models, 'UniformOutput', false);
        if (return_table)
          details = @(f) cellfun (@(m) m.details.(f), models, ...
                                  'UniformOutput', false);
          list = table (details ('family'), details ('format'), ...
                        details ('parameter_size'), ...
                        details ('quantization_level'), ...
                        cellfun (@(m) m.size, models), 'VariableNames', ...
                        {'family', 'format', 'parameter', 'quantization', ...
                         'size'}, 'RowNames', names);
        endif
      endif
      if (strcmp (operation, 'listModels'))
        this.availableModels = names;
      else    # listRunningModels
        this.runningModels = names;
      endif
    endfunction
  endmethods

endclassdef

## Number of values the reference S into VAL yields: every element of a
## structure array for a final field name, every selected cell for a final
## brace index, one otherwise
function n = __nvalues__ (val, s)
  for k = 1:numel (s) - 1
    val = subsref (val, s(k));
  endfor
  n = 1;
  switch (s(end).type)
    case '.'
      if (isstruct (val))
        n = numel (val);
      endif
    case '{}'
      if (iscell (val))
        n = numel (val(s(end).subs{:}));
      endif
  endswitch
endfunction

## Private function for printing inference text output within the screen's limit
function __disp__ (txt)
  ## Get screen size to trim lines to
  cols = terminal_size ()(2) - 4;
  ## Split text by paragraphs
  ptxt = strsplit (txt, "\n");
  pnum = numel (ptxt);
  for i = 1:pnum
    ## Split text by whitespaces and print in each line as many words as they
    ## can fit without exceeding the screen size and push the remaining words
    ## into the next line.
    wtxt = strsplit (strtrim (ptxt{i}));
    wlen = cellfun (@(x) numel (x) + 1, wtxt);
    while (! isempty (find (cumsum (wlen) >= cols, 1)))
      sidx = find (cumsum (wlen) >= cols, 1) - 1;
      disp (strjoin (wtxt(1:sidx)));
      wtxt(1:sidx) = [];
      wlen = cellfun (@(x) numel (x) + 1, wtxt);
    endwhile
    if (numel (wtxt) > 0)
      disp (strjoin (wtxt));
    endif
    if (i < pnum)
      disp ('');
    endif
  endfor
endfunction

## Private function for printing tool_calls in structured json format
function __json__ (tool_calls)
  toolnum = numel (tool_calls);
  if (toolnum == 1)
    disp ("The following toolFunction object must be evaluated:");
    fprintf ("%+25s: '%s'\n", 'name', tool_calls.function.name);
    ModelArgs = fieldnames (tool_calls.function.arguments);
    fargs = cellfun (@(fnames) tool_calls.function.arguments.(fnames), ...
                     ModelArgs, 'UniformOutput', false);
    fargs = cellfun (@__argtext__, fargs, 'UniformOutput', false);
    if (isempty (ModelArgs))
      fprintf ("%+25s: {}\n", 'arguments');
    else
      fprintf ("%+25s: {'%s': %s}\n", 'arguments', ModelArgs{1}, fargs{1});
    endif
    for i = 2:numel (ModelArgs)
      fprintf ("%+26s {'%s': %s}\n", '', ModelArgs{i}, fargs{i});
    endfor
  else
    disp ("The following toolFunction objects must be evaluated:");
    for t = 1:toolnum
      fprintf ("%+25s: '%s'\n", 'name', tool_calls(t).function.name);
      ModelArgs = fieldnames (tool_calls(t).function.arguments);
      fargs = cellfun (@(fnames) tool_calls(t).function.arguments.(fnames), ...
                       ModelArgs, 'UniformOutput', false);
      fargs = cellfun (@__argtext__, fargs, 'UniformOutput', false);
      if (isempty (ModelArgs))
        fprintf ("%+25s: {}\n", 'arguments');
      else
        fprintf ("%+25s: {'%s': %s}\n", 'arguments', ModelArgs{1}, fargs{1});
      endif
      for i = 2:numel (ModelArgs)
        fprintf ("%+26s {'%s': %s}\n", '', ModelArgs{i}, fargs{i});
      endfor
    endfor
  endif
endfunction

## Private function for the text of a tool call's argument: a character
## vector in single quotes, any other value in JSON format
function txt = __argtext__ (val)
  if (ischar (val))
    txt = ["'", val, "'"];
  else
    txt = jsonencode (val);
  endif
endfunction

## Validate an output format schema and render it to a JSON string
function [schema, err] = __schema__ (fmt)
  schema = '';
  err = '';
  if (! isstruct (fmt) || ! isscalar (fmt))
    err = "FORMAT must be a scalar structure.";
    return;
  endif
  if (isempty (fieldnames (fmt)))
    err = "FORMAT must not be an empty structure.";
    return;
  endif
  schema = jsonencode (fmt);
endfunction

## Private function for validating images and returning each of them as a
## base64 encoded string, reading any image file
function [images, err] = __images__ (image)
  images = {};
  err = '';
  if (ischar (image) && isrow (image))
    image = {image};
  elseif (! (iscellstr (image) && ! isempty (image)))
    err = strcat ("IMAGE must be either a character vector or a cell", ...
                  " array of character vectors.");
    return;
  endif
  isfile = cellfun (@(x) any ('.' == x), image(:)');
  images = image(:)';
  for i = find (isfile)
    fid = fopen (images{i}, 'r');
    if (fid < 0)
      err = sprintf ("cannot read image file '%s'.", images{i});
      return;
    endif
    bytes = fread (fid, Inf, 'uint8=>uint8')';
    fclose (fid);
    images{i} = matlab.net.base64encode (bytes);
  endfor
endfunction
