/*
Copyright (C) 2025-2026 Andreas Bertsatos <abertsatos@biol.uoa.gr>

This program is free software; you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation; either version 3 of the License, or (at your option) any later
version.

This program is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
details.

You should have received a copy of the GNU General Public License along with
this program; if not, see <http://www.gnu.org/licenses/>.
*/

#include <octave/oct.h>
#include <octave/parse.h>

#include "./include/Base64.h"
#include "./include/fpng.h"

using namespace std;

DEFMETHOD_DLD (fig2base64, interp, args, nargout,
           "-*- texinfo -*-\n\
 @deftypefn {llms} {@var{base64_string} =} fig2base64 (@var{hfig})\n\
\n\
\n\
This function returns a PNG-type Base64-encoded string @var{base64_string} \
from the figure specified by graphics handle @var{hfig}. \n\
\n\
@end deftypefn")
{
  // Parse input arguments
  if (args.length () != 1)
  {
    error ("fig2base64: invalid number of input arguments.");
  }
  // Get image from figure and save it into a uint8NDArray
  double h = args(0).xdouble_value ("fig2base64: HFIG is not a handle.");
  octave::gh_manager& gh_mgr = interp.get_gh_manager ();
  octave::graphics_object go = gh_mgr.get_object (h);
  if (! go || ! go.isa ("figure"))
  {
    error ("fig2base64: HFIG is not a figure.");
  }
  gh_mgr.process_events ();
  octave_value img = go.get_toolkit ().get_pixels (go);
  uint8NDArray data = img.uint8_array_value ();

  // A toolkit that does not render, such as gnuplot, returns no pixels, and
  // an empty image would abort Octave inside the PNG encoder
  dim_vector dv = data.dims ();
  if (dv.ndims () != 3 || dv(0) < 1 || dv(1) < 1 || dv(2) != 3)
  {
    error ("fig2base64: no pixels to read from HFIG; a graphics toolkit "
           "that renders, such as qt, is required.");
  }

  // Map image from uint8NDArray to unsigned char
  size_t rows = dv(0);
  size_t cols = dv(1);
  uint32_t ch = 3;
  vector<unsigned char> pixels (rows * cols * ch);
  size_t i = 0;
  for (size_t r = 0; r < rows; r++)
  {
    for (size_t c = 0; c < cols; c++)
    {
      pixels[i++] = data(r, c, 0);
      pixels[i++] = data(r, c, 1);
      pixels[i++] = data(r, c, 2);
    }
  }

  // Convert image to base64
  vector<unsigned char> buffer;
  // Convert image to png
  fpng::fpng_init();
  bool ok = fpng::fpng_encode_image_to_memory (pixels.data (), cols, rows,
                                               ch, buffer);
  if (! ok)
  {
    error ("fig2base64: unable to convert image to PNG.");
  }
  string png_data = string(buffer.begin (), buffer.end ());
  string base64 = macaron::Base64::Encode (png_data);

  // Return string_base64 encoded image
  octave_value_list retval (nargout);
  retval(0) = base64;
  return retval;
}
